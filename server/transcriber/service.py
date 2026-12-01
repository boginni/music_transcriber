"""The use cases behind the API, independent of HTTP.

Errors are exceptions the API maps to status codes:
  JobNotFound -> 404, InvalidRequest / NothingSelected -> 400,
  NoNotesFound -> 422, NotEnoughGpuMemory / GpuUnavailable -> 503.

The app works in drafts: a recording is opened first (`open_*`: decoded,
no AI), the user picks the part of it to transcribe, then
`transcribe_draft` makes it a job. Isolating instruments is the slow part
(SAM Audio: ~1/5 of the clip's length per instrument), so with
separation="instruments" only the instruments the user chooses are
isolated. Before transcribing, the app analyzes the clip (`analyze_draft`:
seconds): which instruments play, what style it is, and a recommended
separation and instruments the user confirms or changes.
"""

import time
from collections.abc import Callable
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import BinaryIO

import numpy as np
import torch

from .audio import instruments as instrument_detection
from .audio import pipeline
from .audio.instruments import PROMPTS, Analysis
from .audio.io import load_mix
from .audio.models import NotEnoughGpuMemory, gpu_lock, models
from .audio.pipeline import (
    Options,
    Transcription,
    estimate_raw_seconds,
    estimate_seconds,
    estimate_stems_seconds,
)
from .audio.timing import Timing, detect_timing
from .config import SR
from .history import HistoryStore
from .jobs import (
    TIMING_VERSION,
    DetectedInstrument,
    Job,
    JobNotFound,
    JobStore,
    SkippedPart,
    new_job,
)
from .notation.parts import INSTRUMENT_SPECS, score_order, spec_for
from .progress import Step, progress
from .sheet import build_sheet, set_program
from .steps import STEPS


class InvalidRequest(Exception):
    pass


class Busy(Exception):
    pass


@dataclass
class JobSummary:
    """A library entry."""

    id: str
    title: str
    created: float
    duration: float
    engine: str
    separated: bool
    separation: str
    fast: bool
    hints: list[str]  # names
    parts: list[str]  # names
    clip: list[float] | None  # [start, end] s of the recording; None: all of it


RECORDING = "recording.wav"  # a draft's whole decoded recording
MIN_CLIP_S = 2.0
PEAKS = 1000  # waveform resolution sent to the app

DetectTiming = Callable[[np.ndarray], Timing]
Analyze = Callable[[np.ndarray], Analysis]


class _Timer:
    """Logs how long each step of a request takes."""

    def __init__(self):
        self.t = time.perf_counter()

    def __call__(self, label: str) -> None:
        now = time.perf_counter()
        print(f"  [{now - self.t:6.1f}s] {label}", flush=True)
        self.t = now


class TranscriberService:
    def __init__(
        self,
        store: JobStore,
        transcribe: Callable[..., Transcription] = pipeline.transcribe,
        detect_timing: DetectTiming = detect_timing,
        analyze: Analyze = instrument_detection.analyze,
        unload_when_idle: Callable[[], None] = models.unload_when_idle,
    ):
        self.store = store
        self.history = HistoryStore(store)
        self._transcribe = transcribe
        self._detect_timing = detect_timing
        self._analyze = analyze
        self._unload_when_idle = unload_when_idle

    # ------------------------------------------------------- transcribing

    @staticmethod
    def instruments() -> list[dict]:
        """Instruments that can be named as hints."""
        return [{"id": k, "name": spec.name} for k, spec in INSTRUMENT_SPECS.items()]

    @staticmethod
    def validate_hints(options: Options) -> None:
        # Drums can be isolated (for playback) but not written on a staff.
        known = PROMPTS if options.separation == "instruments" else INSTRUMENT_SPECS
        unknown = [h for h in options.hints if h not in known]
        if unknown:
            raise InvalidRequest(f"Unknown instruments: {', '.join(unknown)}")

    def _new_job(self, filename: str | None, data: BinaryIO) -> tuple[str, str]:
        job_id = self.store.create()
        suffix = Path(filename or "audio.mp3").suffix or ".mp3"
        self.store.save_input(job_id, data, suffix)
        return job_id, Path(filename or "Untitled").stem

    def _copy_job(self, job_id: str) -> tuple[str, str]:
        source = self.store.load(job_id)
        recording = self.store.input(job_id)
        if recording is None:
            raise JobNotFound("This job's recording is gone")
        new_id = self.store.create()
        with recording.open("rb") as f:
            self.store.save_input(new_id, f, recording.suffix)
        return new_id, source.title

    def transcribe_upload(
        self, filename: str | None, data: BinaryIO, options: Options, simplify: bool
    ) -> dict:
        self.validate_hints(options)
        job_id, title = self._new_job(filename, data)
        return self._run(job_id, title, options, simplify)

    def transcribe_again(self, job_id: str, options: Options, simplify: bool) -> dict:
        """A new job from a saved job's recording, e.g. with other options."""
        self.validate_hints(options)
        new_id, title = self._copy_job(job_id)
        return self._run(new_id, title, options, simplify)

    def _run(self, job_id: str, title: str, options: Options, simplify: bool) -> dict:
        try:
            return self._transcribe_job(job_id, title, options, simplify)
        except BaseException:
            self.store.discard(job_id)  # don't leave half a job in the library
            raise

    def _decode(self, job_id: str) -> np.ndarray:
        try:
            mix = load_mix(self.store.input(job_id))
        except Exception as e:  # noqa: BLE001
            raise InvalidRequest(f"Could not decode audio: {e}") from e
        self.store.write_audio(job_id, "mix.wav", mix)
        return mix

    def _transcribe_job(
        self,
        job_id: str,
        title: str,
        options: Options,
        simplify: bool,
        detected: list[DetectedInstrument] | None = None,
        clip: list[float] | None = None,
    ) -> dict:
        """Runs the models on a job folder's recording (decoded and clipped
        already when it's a draft) and saves the job."""
        log = _Timer()
        progress.begin(title, [Step("decode", None, 0.5)])
        try:
            progress.step("decode")
            mix = self.store.read_audio(job_id, "mix.wav")
            if mix is None:
                mix = self._decode(job_id)
            log("decode")
            try:
                result = self._transcribe(mix, options, log=log)
            except torch.OutOfMemoryError as e:
                raise NotEnoughGpuMemory(
                    "Ran out of GPU memory. Close other apps using the GPU and retry."
                ) from e
            progress.step("sheet")
            return self._save_transcription(
                job_id, title, mix, options, simplify, result, detected, clip
            )
        finally:
            progress.end()
            self._unload_when_idle()

    def _save_transcription(
        self,
        job_id: str,
        title: str,
        mix: np.ndarray,
        options: Options,
        simplify: bool,
        result: Transcription,
        detected: list[DetectedInstrument] | None,
        clip: list[float] | None,
    ) -> dict:
        stems = {p: self.store.write_audio(job_id, f"{p}.wav", a) for p, a in result.audio.items()}
        drums = None if result.drums is None else self.store.write_audio(job_id, "drums.wav", result.drums)
        job = new_job(
            job_id,
            title,
            duration=round(mix.shape[1] / SR, 1),
            engine=options.engine,
            separation=options.separation,
            fast=options.fast,
            hints=list(options.hints) if _hints_apply(options) else [],
            timing=result.timing,
            parts=result.parts,
            stems=stems,
            drums=drums,
            skipped=[SkippedPart(s.id, s.reason) for s in result.skipped],
            detected=detected or [DetectedInstrument(**asdict(d)) for d in result.detected],
            programs={p: spec_for(p).program for p in result.parts},
            selection=list(result.parts),
            simplify=simplify,
            clip=clip,
        )
        self.history.start(job_id, job.parts)
        return self._sheet(job)

    # ------------------------------------- open a recording, clip, transcribe

    def open_upload(self, filename: str | None, data: BinaryIO) -> dict:
        """Decodes an uploaded recording (seconds, no AI) into a draft: the
        app shows its waveform to choose the part to transcribe."""
        self.store.prune()
        job_id, title = self._new_job(filename, data)
        return self._open(job_id, title)

    def open_job_recording(self, job_id: str) -> dict:
        """A saved job's recording as a new draft (e.g. another part of it)."""
        self.store.prune()
        new_id, title = self._copy_job(job_id)
        return self._open(new_id, title)

    def _open(self, job_id: str, title: str) -> dict:
        try:
            mix = load_mix(self.store.input(job_id))
        except Exception as e:  # noqa: BLE001
            self.store.discard(job_id)
            raise InvalidRequest(f"Could not decode audio: {e}") from e
        self.store.write_audio(job_id, RECORDING, mix)
        draft = {
            "title": title,
            "created": time.time(),
            "duration": round(mix.shape[1] / SR, 2),
            "peaks": _peaks(mix),
        }
        self.store.save_draft(job_id, draft)
        return {
            "id": job_id,
            "title": title,
            "duration": draft["duration"],
            "peaks": draft["peaks"],
            "url": self.store.url(job_id, RECORDING),
        }

    def _clip(self, job_id: str, draft: dict, start: float | None, end: float | None):
        """The draft's recording between start and end (seconds), and the
        clip as saved with the job (None: the whole recording)."""
        mix = self.store.read_audio(job_id, RECORDING)
        if mix is None:
            raise JobNotFound("This draft's recording is gone")
        duration = mix.shape[1] / SR
        start = 0.0 if start is None else start
        end = duration if end is None else min(end, duration)
        if not 0 <= start < end or end - start < MIN_CLIP_S:
            raise InvalidRequest(f"Choose at least {MIN_CLIP_S:.0f} seconds of the recording")
        whole = start == 0 and end >= duration - 0.05
        clip = mix[:, round(start * SR): round(end * SR)]
        return clip, None if whole else [round(start, 2), round(end, 2)]

    def analyze_draft(self, job_id: str, start: float | None = None, end: float | None = None) -> dict:
        """Which instruments play in a draft's clip and what style it is
        (seconds), and how to transcribe it: the user confirms or changes
        that before the slow part."""
        draft = self.store.load_draft(job_id)
        mix, clip = self._clip(job_id, draft, start, end)
        progress.begin(draft["title"], [Step("detect", None, 1.0)])
        try:
            progress.step("detect")
            with gpu_lock:
                try:
                    analysis = self._analyze(mix)
                except torch.OutOfMemoryError as e:
                    raise NotEnoughGpuMemory(
                        "Ran out of GPU memory. Close other apps using the GPU and retry."
                    ) from e
        finally:
            progress.end()
            self._unload_when_idle()
        found = analysis.instruments
        rec = instrument_detection.recommend(analysis)
        draft["detection"] = {
            "clip": clip,
            "detected": [d.to_json() for d in found],
            "suggested": instrument_detection.suggested(found),
            "styles": analysis.styles,
            "style": analysis.style,
            "recommended": {
                "separation": rec.separation,
                "instruments": rec.instruments,
                "reason": rec.reason,
            },
        }
        self.store.save_draft(job_id, draft)
        return self._detection_response(job_id, draft["title"], mix.shape[1] / SR, draft["detection"])

    @staticmethod
    def _detection_response(job_id: str, title: str, duration: float, detection: dict) -> dict:
        one = estimate_seconds(duration, 1, False)
        fixed = estimate_seconds(duration, 0, False)
        return {
            "id": job_id,
            "title": title,
            "duration": round(duration, 2),
            "instruments": [
                {
                    "id": d["id"],
                    "name": spec_for(d["id"]).name,
                    "share": d["share"],
                    "seconds": d["seconds"],
                    "suggested": d["id"] in detection["suggested"],
                }
                for d in detection["detected"]
            ],
            "style": detection.get("style"),
            "styles": detection.get("styles", {}),
            "recommended": detection.get("recommended"),
            # Seconds. Isolating: fixed + per isolation + per transcription
            # (one pitched instrument is transcribed once, from the
            # recording; drums are isolated, not transcribed). raw / stems:
            # the whole run in those modes.
            "estimate": {
                "fixed": round(fixed, 1),
                "isolate": round(estimate_seconds(duration, 0, True) - fixed, 1),
                "transcribe": round(one - estimate_seconds(duration, 0, True), 1),
                "transcribe_fast": round(
                    estimate_seconds(duration, 1, False, fast=True) - estimate_seconds(duration, 0, True), 1
                ),
                "raw": round(estimate_raw_seconds(duration), 1),
                "raw_fast": round(estimate_raw_seconds(duration, fast=True), 1),
                "stems": round(estimate_stems_seconds(duration), 1),
                "stems_fast": round(estimate_stems_seconds(duration, fast=True), 1),
            },
        }

    def transcribe_draft(
        self,
        job_id: str,
        options: Options,
        simplify: bool,
        start: float | None = None,
        end: float | None = None,
    ) -> dict:
        """Transcribes a draft's clip; it becomes a job. With
        separation="instruments", `options.hints` are the instruments chosen
        from its detection: exactly those are isolated. On failure the draft
        stays, so it can be retried."""
        draft = self.store.load_draft(job_id)
        if options.separation != "instruments" and "drums" in options.hints:
            # Drums are only isolated (for playback), never named to MuScriptor.
            options = Options(
                engine=options.engine, separation=options.separation, fast=options.fast,
                hints=tuple(h for h in options.hints if h != "drums"),
            )
        self.validate_hints(options)
        detected = None
        if options.separation == "instruments":
            if not [h for h in options.hints if h != "drums"]:
                raise InvalidRequest("Choose at least one instrument besides drums")
            found = {d["id"]: d for d in (draft.get("detection") or {}).get("detected", [])}
            detected = [
                DetectedInstrument(h, found[h]["share"], found[h]["seconds"], found[h]["peak"])
                if h in found else DetectedInstrument(h, 0.0, 0.0, 0.0)
                for h in options.hints
            ]
        mix, clip = self._clip(job_id, draft, start, end)
        self.store.write_audio(job_id, "mix.wav", mix)
        sheet = self._transcribe_job(job_id, draft["title"], options, simplify, detected, clip)
        self.store.finish_draft(job_id)
        return sheet

    def _sheet(self, job: Job) -> dict:
        sheet = build_sheet(job, self.store)
        sheet["history"] = self.history.ensure(job.id, job.parts).to_json()
        self.store.save(job)
        self.store.save_sheet(job.id, sheet)
        return sheet

    # ------------------------------------------------ editing history

    @staticmethod
    def steps() -> list[dict]:
        """The post-processing steps that can be run on a job."""
        return [
            {"id": k, "name": s.name, "description": s.description} for k, s in STEPS.items()
        ]

    def run_step(self, job_id: str, step_id: str) -> dict:
        """Runs a post-processing step on the current notes (seconds, no
        AI): a new version of them, and the sheet rebuilt."""
        step = STEPS.get(step_id)
        if step is None:
            raise InvalidRequest(f"Unknown step: {step_id}")
        job = self.store.load(job_id)
        history = self.history.ensure(job_id, job.parts)
        progress.begin(job.title, [Step("cleanup", None, 1.0)])
        try:
            progress.step("cleanup")
            parts = step.run(job, self.store, job.parts)
        finally:
            progress.end()
        self.history.add(job_id, history, step_id, parts)
        self._set_parts(job, parts)
        return self._sheet(job)

    def restore_version(self, job_id: str, version_id: int) -> dict:
        """Makes an earlier version of the notes current (a step run after
        this starts a new branch from it)."""
        job = self.store.load(job_id)
        history = self.history.ensure(job_id, job.parts)
        try:
            parts = self.history.restore(job_id, history, version_id)
        except KeyError as e:
            raise JobNotFound(f"No version {version_id}") from e
        self._set_parts(job, parts)
        return self._sheet(job)

    @staticmethod
    def _set_parts(job: Job, parts: dict) -> None:
        shown = set(job.selection)
        job.parts = parts
        job.selection = [p for p in parts if p in shown] or list(parts)
        for p in parts:
            job.programs.setdefault(p, spec_for(p).program)

    # ------------------------------------------------------- saved jobs

    def rescore(self, job_id: str, parts: list[str], simplify: bool) -> dict:
        """The sheet again with other parts / simplify: no AI, seconds."""
        job = self.store.load(job_id)
        self._refresh_timing(job)
        job.selection = [p for p in parts if p in job.parts]
        job.simplify = simplify
        return self._sheet(job)

    def set_instrument(self, job_id: str, part: str, program: int) -> int:
        """Remembers which General MIDI instrument the app plays a part with
        (the app synthesizes it), so reopening the job keeps it."""
        job = self.store.load(job_id)
        if part not in job.parts:
            raise JobNotFound("Unknown part")
        if not 0 <= program <= 127:
            raise InvalidRequest("program must be 0-127")
        job.programs[part] = program
        self.store.save(job)
        sheet = self.store.load_sheet(job_id)
        if sheet is not None:
            set_program(sheet, part, program)
            self.store.save_sheet(job_id, sheet)
        return program

    def list_jobs(self) -> list[JobSummary]:
        return [
            JobSummary(
                id=j.id,
                title=j.title,
                created=j.created,
                duration=j.duration,
                engine=j.engine,
                separated=j.separation != "none",
                separation=j.separation,
                fast=j.fast,
                hints=[spec_for(h).name for h in j.hints],
                parts=[spec_for(p).name for p in score_order(j.parts)],
                clip=j.clip,
            )
            for j in self.store.all()
        ]

    def open_job(self, job_id: str) -> dict:
        """The last sheet, instantly; rebuilt when it was saved by an older
        version (or with an outdated beat grid)."""
        job = self.store.load(job_id)
        sheet = self.store.load_sheet(job_id) or {}
        outdated = any(k not in sheet for k in ("score", "separation", "history"))
        if self._refresh_timing(job) or outdated:
            return self._sheet(job)
        return sheet

    @staticmethod
    def free_gpu() -> list[str]:
        """Unloads every model now (they also go after a minute idle)."""
        if not gpu_lock.acquire(blocking=False):
            raise Busy("The GPU is busy with a transcription")
        try:
            return models.unload_all()
        finally:
            gpu_lock.release()

    def delete_job(self, job_id: str) -> None:
        self.store.delete(job_id)

    def _refresh_timing(self, job: Job) -> bool:
        """Re-detects an old job's beat grid with the current detector."""
        if job.timing_version == TIMING_VERSION:
            return False
        mix = self.store.read_audio(job.id, "mix.wav")
        if mix is None:
            return False
        with gpu_lock:
            timing = self._detect_timing(mix)
        print(f"Re-detected beat grid for {job.id}: {job.timing} -> {timing}")
        job.timing = timing
        job.timing_version = TIMING_VERSION
        return True


def _peaks(mix: np.ndarray, n: int = PEAKS) -> list[float]:
    """The waveform's loudest sample per slice, 0..1, for drawing it."""
    mono = np.abs(mix).max(axis=0)
    if mono.size == 0:
        return []
    edges = np.linspace(0, mono.size, min(n, mono.size) + 1).astype(int)
    peaks = np.maximum.reduceat(mono, edges[:-1])
    top = float(peaks.max()) or 1.0
    return [round(float(p) / top, 3) for p in peaks]


def _hints_apply(options: Options) -> bool:
    return options.separation == "instruments" or (
        options.engine in ("muscriptor", "yourmt3") and options.separation == "none"
    )

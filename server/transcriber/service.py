"""The use cases behind the API, independent of HTTP.

Errors are exceptions the API maps to status codes:
  JobNotFound -> 404, InvalidRequest / NothingSelected -> 400,
  NoNotesFound -> 422, NotEnoughGpuMemory / GpuUnavailable -> 503.

Isolating instruments is the slow part (SAM Audio: ~1/5 of the song's
length per instrument), so with separation="instruments" the app first asks
which instruments are in the recording (`detect_*`: seconds), lets the user
choose, then transcribes that draft (`transcribe_draft`) isolating only
those.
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
from .audio.instruments import PROMPTS, Detection
from .audio.io import load_mix
from .audio.models import NotEnoughGpuMemory, gpu_lock
from .audio.pipeline import Options, Transcription, estimate_seconds
from .audio.timing import Timing, detect_timing
from .config import SR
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


class InvalidRequest(Exception):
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


DetectTiming = Callable[[np.ndarray], Timing]
DetectInstruments = Callable[[np.ndarray], list[Detection]]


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
        detect_instruments: DetectInstruments = instrument_detection.detect,
    ):
        self.store = store
        self._transcribe = transcribe
        self._detect_timing = detect_timing
        self._detect_instruments = detect_instruments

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
    ) -> dict:
        """Runs the models on a job folder's recording (decoded already when
        it's a draft) and saves the job."""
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
            return self._save_transcription(job_id, title, mix, options, simplify, result, detected)
        finally:
            progress.end()

    def _save_transcription(
        self,
        job_id: str,
        title: str,
        mix: np.ndarray,
        options: Options,
        simplify: bool,
        result: Transcription,
        detected: list[DetectedInstrument] | None,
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
        )
        return self._sheet(job)

    # ------------------------------------------- detect, choose, transcribe

    def detect_upload(self, filename: str | None, data: BinaryIO) -> dict:
        """Which instruments are in an uploaded recording (seconds): a draft
        the app shows for the user to choose what to isolate."""
        self.store.prune()
        job_id, title = self._new_job(filename, data)
        return self._detect(job_id, title)

    def detect_again(self, job_id: str) -> dict:
        """The same for a saved job's recording (a new draft)."""
        self.store.prune()
        new_id, title = self._copy_job(job_id)
        return self._detect(new_id, title)

    def _detect(self, job_id: str, title: str) -> dict:
        progress.begin(title, [Step("decode", None, 0.5), Step("detect", None, 1.0)])
        try:
            progress.step("decode")
            mix = self._decode(job_id)
            progress.step("detect")
            with gpu_lock:
                try:
                    found = self._detect_instruments(mix)
                except torch.OutOfMemoryError as e:
                    raise NotEnoughGpuMemory(
                        "Ran out of GPU memory. Close other apps using the GPU and retry."
                    ) from e
        except BaseException:
            self.store.discard(job_id)
            raise
        finally:
            progress.end()
        draft = {
            "title": title,
            "created": time.time(),
            "duration": round(mix.shape[1] / SR, 1),
            "detected": [d.to_json() for d in found],
            "suggested": instrument_detection.suggested(found),
        }
        self.store.save_draft(job_id, draft)
        return self._draft_response(job_id, draft)

    @staticmethod
    def _draft_response(job_id: str, draft: dict) -> dict:
        duration = draft["duration"]
        one = estimate_seconds(duration, 1, False)
        fixed = estimate_seconds(duration, 0, False)
        return {
            "id": job_id,
            "title": draft["title"],
            "duration": duration,
            "instruments": [
                {
                    "id": d["id"],
                    "name": spec_for(d["id"]).name,
                    "share": d["share"],
                    "seconds": d["seconds"],
                    "suggested": d["id"] in draft["suggested"],
                }
                for d in draft["detected"]
            ],
            # Seconds for the chosen ones: fixed + per isolation + per
            # transcription (one pitched instrument is transcribed once,
            # from the recording; drums are isolated, not transcribed).
            "estimate": {
                "fixed": round(fixed, 1),
                "isolate": round(estimate_seconds(duration, 0, True) - fixed, 1),
                "transcribe": round(one - estimate_seconds(duration, 0, True), 1),
                "transcribe_fast": round(
                    estimate_seconds(duration, 1, False, fast=True) - estimate_seconds(duration, 0, True), 1
                ),
            },
        }

    def transcribe_draft(self, job_id: str, chosen: list[str], options: Options, simplify: bool) -> dict:
        """Isolates and transcribes the instruments the user chose from a
        detection. On failure the draft stays, so it can be retried."""
        draft = self.store.load_draft(job_id)
        if not chosen:
            raise InvalidRequest("Choose at least one instrument")
        if not [c for c in chosen if c != "drums"]:
            raise InvalidRequest("Choose at least one instrument besides drums")
        options = Options(
            engine=options.engine, separation="instruments", fast=options.fast, hints=tuple(chosen)
        )
        self.validate_hints(options)
        by_id = {d["id"]: d for d in draft["detected"]}
        detected = [
            DetectedInstrument(c, by_id[c]["share"], by_id[c]["seconds"], by_id[c]["peak"])
            if c in by_id else DetectedInstrument(c, 0.0, 0.0, 0.0)
            for c in chosen
        ]
        sheet = self._transcribe_job(job_id, draft["title"], options, simplify, detected)
        self.store.finish_draft(job_id)
        return sheet

    def _sheet(self, job: Job) -> dict:
        sheet = build_sheet(job, self.store)
        self.store.save(job)
        self.store.save_sheet(job.id, sheet)
        return sheet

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
            )
            for j in self.store.all()
        ]

    def open_job(self, job_id: str) -> dict:
        """The last sheet, instantly; rebuilt when it was saved by an older
        version (or with an outdated beat grid)."""
        job = self.store.load(job_id)
        sheet = self.store.load_sheet(job_id) or {}
        if self._refresh_timing(job) or "score" not in sheet or "separation" not in sheet:
            return self._sheet(job)
        return sheet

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


def _hints_apply(options: Options) -> bool:
    return options.separation == "instruments" or (
        options.engine == "muscriptor" and options.separation == "none"
    )

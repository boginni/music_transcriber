"""The use cases behind the API, independent of HTTP.

Errors are exceptions the API maps to status codes:
  JobNotFound / ProjectNotFound -> 404, InvalidRequest / NothingSelected ->
  400, NoNotesFound -> 422, NotEnoughGpuMemory / GpuUnavailable -> 503.

The app works in projects: a recording is uploaded once (`create_project`:
decoded, no AI), then the user cuts clips from it, analyzes them
(`analyze`: seconds; which instruments play, what style it is, and a
recommended way to transcribe) and transcribes them (`transcribe`:
minutes), as often as they like. Isolating instruments is the slow part
(SAM Audio: ~1/5 of the clip's length per instrument), so with
separation="instruments" only the instruments the user chooses are
isolated.
"""

import re
import time
from collections import Counter
from collections.abc import Callable
from dataclasses import asdict, replace
from pathlib import Path
from typing import BinaryIO

import numpy as np
import torch

from .audio import engines, pipeline
from .audio import instruments as instrument_detection
from .audio.instruments import PROMPTS, Analysis
from .audio.io import load_mix, read_wav, write_wav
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
from .notation.parts import INSTRUMENT_SPECS, spec_for
from .progress import Busy, Step, progress
from .projects import (
    RECORDING,
    AnalysisRecord,
    Clip,
    Project,
    ProjectStore,
    new_sub_id,
)
from .sheet import build_sheet, set_program
from .steps import STEPS


class InvalidRequest(Exception):
    pass


MIN_CLIP_S = 2.0
MAX_PROMPT = 200  # characters of an own part's description
_OWN_ID = re.compile(r"[a-z0-9_]{1,40}")
PEAKS = 1000  # waveform resolution sent to the app

DetectTiming = Callable[[np.ndarray], Timing]
Analyze = Callable[..., Analysis]  # (mix, size=PE-A-Frame size)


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
        projects: ProjectStore | None = None,
        drum_hits: Callable[..., list] = engines.drum_hits,
    ):
        self.store = store
        self.projects = projects or ProjectStore(store.root / "projects")
        self.history = HistoryStore(store)
        self._transcribe = transcribe
        self._detect_timing = detect_timing
        self._analyze = analyze
        self._unload_when_idle = unload_when_idle
        self._drum_hits = drum_hits

    # ------------------------------------------------------- transcribing

    @staticmethod
    def instruments() -> list[dict]:
        """Instruments that can be named as hints (drums: separated and
        transcribed on their own)."""
        pitched = [{"id": k, "name": spec.name} for k, spec in INSTRUMENT_SPECS.items()]
        return [*pitched, {"id": engines.DRUMS, "name": spec_for(engines.DRUMS).name}]

    @staticmethod
    def validate_hints(options: Options) -> None:
        if options.parts and options.separation != "instruments":
            raise InvalidRequest("Own parts are only isolated with separation=instruments")
        own = [r.id for r in options.parts]
        for r in options.parts:
            if not _OWN_ID.fullmatch(r.id) or r.id in PROMPTS:
                raise InvalidRequest(f"Not a valid id for an own part: {r.id!r}")
            if not r.name.strip() or not r.prompt.strip() or len(r.prompt) > MAX_PROMPT:
                raise InvalidRequest(f"{r.id}: give it a name and a description")
            if r.label is not None and r.label not in INSTRUMENT_SPECS:
                raise InvalidRequest(f"{r.id}: unknown instrument to transcribe as: {r.label}")
        if len(set(own)) != len(own) or not set(own) <= set(options.hints):
            raise InvalidRequest("Own parts must have distinct ids, each among the instruments")
        # Drums need a cut of their own: they're dropped below without one.
        known = PROMPTS if options.separation == "instruments" else INSTRUMENT_SPECS
        unknown = [h for h in options.hints if h not in known and h not in own]
        if unknown:
            raise InvalidRequest(f"Unknown instruments: {', '.join(unknown)}")

    # ------------------------------------------------------------ projects

    def create_project(self, filename: str | None, data: BinaryIO) -> dict:
        """A project from an uploaded recording: decoded (seconds, no AI),
        for its waveform and to cut clips from."""
        self.projects.prune()
        self.store.prune()
        project_id = self.projects.create()
        try:
            path = self.projects.save_input(project_id, data, Path(filename or "audio.mp3").suffix or ".mp3")
            mix = load_mix(path)
        except Exception as e:  # noqa: BLE001
            self.projects.discard(project_id)
            raise InvalidRequest(f"Could not decode audio: {e}") from e
        write_wav(self.projects.path(project_id, RECORDING), mix)
        self.projects.save(
            Project(
                id=project_id,
                title=Path(filename or "Untitled").stem,
                created=time.time(),
                duration=round(mix.shape[1] / SR, 2),
                peaks=_peaks(mix),
            )
        )
        return self.project(project_id)

    def list_projects(self) -> list[dict]:
        """Every project, newest first, with how much it holds."""
        jobs = Counter(j.project for j in self.store.all())
        return [
            {
                "id": p.id,
                "title": p.title,
                "created": p.created,
                "duration": p.duration,
                "clips": len(p.clips),
                "analyses": len(p.analyses),
                "transcriptions": jobs[p.id],
            }
            for p in self.projects.all()
        ]

    def project(self, project_id: str) -> dict:
        """A project with its clips, analyses and transcriptions (newest
        first), and its recording's waveform."""
        p = self.projects.load(project_id)
        return {
            "id": p.id,
            "title": p.title,
            "created": p.created,
            "duration": p.duration,
            "peaks": p.peaks,
            "url": self.projects.url(p.id, RECORDING),
            "clips": [asdict(c) for c in sorted(p.clips, key=lambda c: (c.start, c.end))],
            "analyses": [
                _analysis_summary(a) for a in sorted(p.analyses, key=lambda a: -a.created)
            ],
            "transcriptions": [
                _job_summary(j) for j in self.store.all() if j.project == project_id
            ],
        }

    def rename_project(self, project_id: str, title: str) -> dict:
        title = _name(title)
        if not title:
            raise InvalidRequest("A project needs a title")
        self.projects.update(project_id, lambda p: setattr(p, "title", title))
        return self.project(project_id)

    def delete_project(self, project_id: str) -> None:
        """Deletes a project, its recording and all its transcriptions."""
        self.projects.load(project_id)  # 404 first
        for job in self.store.all():
            if job.project == project_id:
                self.store.delete(job.id)
        self.projects.delete(project_id)

    # --------------------------------------------------------------- clips

    def add_clip(self, project_id: str, start: float, end: float, name: str = "") -> dict:
        """A part of the recording (seconds). The same part twice is the
        same clip: it's returned (named, if it had no name)."""
        name = _name(name)

        def add(p: Project) -> None:
            nonlocal clip
            s, e = _clip_range(p, start, end)
            clip = p.find_clip(s, e)
            if clip is None:
                clip = Clip(new_sub_id(), s, e, name, time.time())
                p.clips.append(clip)
            elif name and not clip.name:
                clip.name = name

        clip: Clip | None = None
        self.projects.update(project_id, add)
        return asdict(clip)

    def rename_clip(self, project_id: str, clip_id: str, name: str) -> dict:
        p = self.projects.update(project_id, lambda p: setattr(p.clip(clip_id), "name", _name(name)))
        return asdict(p.clip(clip_id))

    def delete_clip(self, project_id: str, clip_id: str) -> None:
        """Deletes a clip with its analyses and transcriptions."""

        def remove(p: Project) -> None:
            p.clip(clip_id)  # 404 when unknown
            p.clips = [c for c in p.clips if c.id != clip_id]
            p.analyses = [a for a in p.analyses if a.clip != clip_id]

        self.projects.update(project_id, remove)
        for job in self.store.all():
            if job.project == project_id and job.clip_id == clip_id:
                self.store.delete(job.id)

    def _cut(self, project: Project, clip: Clip) -> np.ndarray:
        mix = read_wav(self.projects.path(project.id, RECORDING))
        return mix[:, round(clip.start * SR): round(clip.end * SR)]

    # ------------------------------------------------------------ analyses

    def analyze(self, project_id: str, clip_id: str, name: str = "", detector: str = "large") -> dict:
        """Which instruments play in a clip and what style it is (seconds),
        and how to transcribe it: saved with the project, then confirmed or
        changed by the user before the slow part."""
        project = self.projects.load(project_id)
        clip = project.clip(clip_id)
        mix = self._cut(project, clip)
        progress.begin(project.title, [Step("detect", None, 1.0)])
        try:
            progress.step("detect")
            with gpu_lock:
                try:
                    analysis = self._analyze(mix, size=detector)
                except torch.OutOfMemoryError as e:
                    raise NotEnoughGpuMemory(
                        "Ran out of GPU memory. Close other apps using the GPU and retry."
                    ) from e
        finally:
            progress.end()
            self._unload_when_idle()
        found = analysis.instruments
        rec = instrument_detection.recommend(analysis)
        record = AnalysisRecord(
            id=new_sub_id(),
            clip=clip_id,
            detection={
                "detected": [d.to_json() for d in found],
                "suggested": instrument_detection.suggested(found),
                "styles": analysis.styles,
                "style": analysis.style,
                "recommended": {
                    "separation": rec.separation,
                    "instruments": rec.instruments,
                    "reason": rec.reason,
                },
            },
            name=_name(name),
            created=time.time(),
            detector=detector,
        )
        self.projects.update(project_id, lambda p: p.analyses.append(record))
        return _detection_response(project, clip, record)

    def analysis(self, project_id: str, analysis_id: str) -> dict:
        """A saved analysis, to transcribe from it again."""
        project = self.projects.load(project_id)
        record = project.analysis(analysis_id)
        return _detection_response(project, project.clip(record.clip), record)

    def rename_analysis(self, project_id: str, analysis_id: str, name: str) -> dict:
        p = self.projects.update(
            project_id, lambda p: setattr(p.analysis(analysis_id), "name", _name(name))
        )
        return _analysis_summary(p.analysis(analysis_id))

    def delete_analysis(self, project_id: str, analysis_id: str) -> None:
        """Deletes an analysis; transcriptions that followed it stay."""

        def remove(p: Project) -> None:
            p.analysis(analysis_id)  # 404 when unknown
            p.analyses = [a for a in p.analyses if a.id != analysis_id]

        self.projects.update(project_id, remove)
        for job in self.store.all():
            if job.project == project_id and job.analysis == analysis_id:
                job.analysis = None
                self.store.save(job)

    # -------------------------------------------------------- transcribing

    def transcribe(
        self,
        project_id: str,
        clip_id: str,
        options: Options,
        simplify: bool,
        analysis_id: str | None = None,
        name: str = "",
    ) -> dict:
        """Transcribes a clip: a new transcription of the project. With
        separation="instruments", `options.hints` are the instruments chosen
        (from the analysis, if any): exactly those are isolated."""
        project = self.projects.load(project_id)
        clip = project.clip(clip_id)
        record = project.analysis(analysis_id) if analysis_id else None
        if options.separation != "instruments" and "drums" in options.hints:
            # Drums are only isolated (for playback), never named to MuScriptor.
            options = replace(options, hints=tuple(h for h in options.hints if h != "drums"))
        self.validate_hints(options)
        detected = None
        if options.separation == "instruments":
            if not [h for h in options.hints if h != "drums"]:
                raise InvalidRequest("Choose at least one instrument besides drums")
            found = {d["id"]: d for d in (record.detection["detected"] if record else [])}
            detected = [
                DetectedInstrument(h, found[h]["share"], found[h]["seconds"], found[h]["peak"])
                if h in found else DetectedInstrument(h, 0.0, 0.0, 0.0)
                for h in options.hints
            ]
        if running := progress.running():
            raise Busy(running)
        job_id = self.store.create()
        try:
            mix = self._cut(project, clip)
            self.store.write_audio(job_id, "mix.wav", mix)
            links = dict(project=project_id, clip_id=clip_id, analysis=analysis_id, name=_name(name))
            return self._transcribe_job(
                job_id, project.title, mix, options, simplify, detected,
                None if project.is_whole(clip) else [clip.start, clip.end], links,
            )
        except BaseException:
            self.store.discard(job_id)  # don't leave half a job behind
            raise

    def rename_transcription(self, job_id: str, name: str) -> dict:
        job = self.store.load(job_id)
        job.name = _name(name)
        self.store.save(job)
        sheet = self.store.load_sheet(job_id)
        if sheet is not None:
            sheet["name"] = job.name
            self.store.save_sheet(job_id, sheet)
        return _job_summary(job)

    def _transcribe_job(
        self,
        job_id: str,
        title: str,
        mix: np.ndarray,
        options: Options,
        simplify: bool,
        detected: list[DetectedInstrument] | None,
        clip: list[float] | None,
        links: dict,
    ) -> dict:
        """Runs the models on a clip and saves the job."""
        log = _Timer()
        progress.begin(title, [Step("decode", None, 0.5)])
        try:
            progress.step("decode")
            try:
                result = self._transcribe(mix, options, log=log)
            except torch.OutOfMemoryError as e:
                raise NotEnoughGpuMemory(
                    "Ran out of GPU memory. Close other apps using the GPU and retry."
                ) from e
            progress.step("sheet")
            return self._save_transcription(
                job_id, title, mix, options, simplify, result, detected, clip, links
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
        links: dict,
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
            isolator=options.isolator if options.separation == "instruments" else None,
            muscriptor=options.muscriptor if options.engine == "muscriptor" else None,
            labels={p: m for p, m in options.labels if m != "all"}
            if options.separation == "instruments" else {},
            own_parts={
                r.id: {"name": r.name, "prompt": r.prompt, "label": r.label} for r in options.parts
            },
            timing=result.timing,
            parts=result.parts,
            stems=stems,
            drums=drums,
            skipped=[SkippedPart(s.id, s.reason) for s in result.skipped],
            detected=detected or [DetectedInstrument(**asdict(d)) for d in result.detected],
            programs={},
            selection=list(result.parts),
            simplify=simplify,
            clip=clip,
            **links,
        )
        job.programs = {p: job.catalogue.spec(p).program for p in result.parts}
        self.history.start(job_id, job.parts)
        return self._sheet(job)

    def _sheet(self, job: Job) -> dict:
        sheet = build_sheet(job, self.store)
        sheet["history"] = self.history.ensure(job.id, job.parts).to_json()
        _link(sheet, job)
        self.store.save(job)
        self.store.save_sheet(job.id, sheet)
        return sheet

    # ------------------------------------------------ editing history

    @staticmethod
    def steps() -> list[dict]:
        """The post-processing steps that can be run on a job."""
        return [
            {
                "id": k,
                "name": s.name,
                "description": s.description,
                "setting": s.setting.to_json() if s.setting else None,
            }
            for k, s in STEPS.items()
        ]

    def run_step(self, job_id: str, step_id: str, value: float | None = None) -> dict:
        """Runs a post-processing step on the current notes (seconds, no
        AI): a new version of them, and the sheet rebuilt."""
        step = STEPS.get(step_id)
        if step is None:
            raise InvalidRequest(f"Unknown step: {step_id}")
        job = self.store.load(job_id)
        history = self.history.ensure(job_id, job.parts)
        # Seconds on the CPU: it runs beside a GPU task, without its progress.
        reporting = progress.running() is None
        if reporting:
            try:
                progress.begin(job.title, [Step("cleanup", None, 1.0)])
                progress.step("cleanup")
            except Busy:
                reporting = False
        try:
            setting = step.setting.clamp(value) if step.setting else None
            # The steps judge pitches and sustains; drum hits are left as heard.
            pitched = {p: n for p, n in job.parts.items() if not job.catalogue.spec(p).percussion}
            done = step.run(job, self.store, pitched, setting)
            parts = {p: done.get(p, n) if p in pitched else n for p, n in job.parts.items()}
        finally:
            if reporting:
                progress.end()
        self.history.add(job_id, history, step_id, parts)
        self._set_parts(job, parts)
        return self._sheet(job)

    def transcribe_drums(self, job_id: str) -> dict:
        """Writes the drums of a job transcribed before they were: a new
        version with a drum part, from its separated drums."""
        job = self.store.load(job_id)
        audio = self.store.read_audio(job.id, job.drums) if job.drums else None
        if audio is None:
            raise InvalidRequest("This transcription has no separated drums")
        history = self.history.ensure(job_id, job.parts)
        progress.begin(job.title, [Step("transcribe", engines.DRUMS, 1.0)])
        try:
            progress.step("transcribe", engines.DRUMS)
            with gpu_lock:
                try:
                    hits = self._drum_hits(audio, job.fast, size=job.muscriptor or "large")
                except torch.OutOfMemoryError as e:
                    raise NotEnoughGpuMemory(
                        "Ran out of GPU memory. Close other apps using the GPU and retry."
                    ) from e
        finally:
            progress.end()
            self._unload_when_idle()
        parts = {**job.parts, engines.DRUMS: hits}
        self.history.add(job_id, history, "transcribe_drums", parts)
        self._set_parts(job, parts)
        if engines.DRUMS not in job.selection:
            job.selection.append(engines.DRUMS)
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
            job.programs.setdefault(p, job.catalogue.spec(p).program)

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

    def open_job(self, job_id: str) -> dict:
        """The last sheet, instantly; rebuilt when it was saved by an older
        version (or with an outdated beat grid)."""
        job = self.store.load(job_id)
        sheet = self.store.load_sheet(job_id) or {}
        outdated = any(k not in sheet for k in ("score", "separation", "history"))
        if self._refresh_timing(job) or outdated:
            return self._sheet(job)
        return _link(sheet, job)

    @staticmethod
    def free_gpu() -> list[str]:
        """Unloads every model now (they also go after a minute idle)."""
        if not gpu_lock.acquire(blocking=False):
            raise Busy(progress.running() or "a task")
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
        # Not behind a running transcription: it opens as saved, and is
        # refreshed the next time the GPU is free.
        if not gpu_lock.acquire(blocking=False):
            return False
        try:
            timing = self._detect_timing(mix)
        finally:
            gpu_lock.release()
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
        options.engine == "muscriptor" and options.separation == "none"
    )


def _name(value: str | None) -> str:
    return " ".join((value or "").split())[:120]


def _clip_range(project: Project, start: float, end: float) -> tuple[float, float]:
    start = max(0.0, start)
    end = min(end, project.duration)
    if not start < end or end - start < MIN_CLIP_S:
        raise InvalidRequest(f"Choose at least {MIN_CLIP_S:.0f} seconds of the recording")
    return round(start, 2), round(end, 2)


def _link(sheet: dict, job: Job) -> dict:
    """Where a sheet belongs: its project, clip and analysis, and its name."""
    sheet.update(project=job.project, clip_id=job.clip_id, analysis=job.analysis, name=job.name)
    return sheet


def _job_summary(j: Job) -> dict:
    """A transcription as listed in its project."""
    return {
        "id": j.id,
        "name": j.name,
        "title": j.title,
        "created": j.created,
        "duration": j.duration,
        "engine": j.engine,
        "separated": j.separation != "none",
        "separation": j.separation,
        "fast": j.fast,
        "isolator": j.isolator,
        "muscriptor": j.muscriptor,
        "labels": {j.catalogue.spec(p).name: m for p, m in j.labels.items()},
        "hints": [j.catalogue.spec(h).name for h in j.hints],
        "parts": [j.catalogue.spec(p).name for p in j.catalogue.order(j.parts)],
        "clip": j.clip,
        "clip_id": j.clip_id,
        "analysis": j.analysis,
    }


def _analysis_summary(a: AnalysisRecord) -> dict:
    """An analysis as listed in its project."""
    d = a.detection
    return {
        "id": a.id,
        "name": a.name,
        "clip": a.clip,
        "created": a.created,
        "detector": a.detector,
        "style": d.get("style"),
        "recommended": (d.get("recommended") or {}).get("separation"),
        "suggested": [spec_for(i).name for i in d.get("suggested", []) if i != "drums"],
    }


def _detection_response(project: Project, clip: Clip, record: AnalysisRecord) -> dict:
    detection = record.detection
    duration = clip.end - clip.start
    one = estimate_seconds(duration, 1, False)
    fixed = estimate_seconds(duration, 0, False)
    return {
        "id": record.id,
        "name": record.name,
        "clip": record.clip,
        "title": project.title,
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

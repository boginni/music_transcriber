"""Transcriptions: one folder per job under OUTPUT. Each belongs to a
project (see projects.py), which holds the recording.

  <id>/mix.wav          the transcribed clip of the recording (what the app
                        plays)
  <id>/<part>.wav       separated audio of a part; drums.wav for playback
  <id>/job.json         the Job: notes and settings, everything to rebuild
                        the sheet without the AI models
  <id>/input.<ext>      jobs from before projects: their own recording copy
  <id>/sheet.json       the last sheet sent to the app (reopening is instant)
  <id>/score.*          exports (MusicXML, MIDI)
  <id>/versions/        every version of the notes (see history.py)

Its files are served at /files/<id>/<name> (see api.py).
"""

import json
import re
import shutil
import time
import uuid
from dataclasses import asdict, dataclass, field
from pathlib import Path

import numpy as np

from .audio.engines import NoteEvent
from .audio.io import read_wav, write_wav
from .audio.timing import Timing
from .notation.parts import Catalogue

_ID = re.compile(r"[0-9a-f]{12}")

# Bump when tempo/downbeat detection improves: older saved jobs get their beat
# grid re-detected (and their sheet rebuilt) the next time they're opened.
TIMING_VERSION = 2


class JobNotFound(Exception):
    pass


@dataclass
class SkippedPart:
    id: str
    reason: str


@dataclass
class DetectedInstrument:
    id: str
    share: float  # of the recording it sounds in, 0..1 (0: named, not detected)
    seconds: float
    peak: float


@dataclass
class Job:
    id: str
    title: str
    created: float  # unix time
    duration: float  # of the recording, seconds
    engine: str
    separation: str  # none | stems | instruments
    fast: bool
    hints: list[str]  # instruments the user named
    timing: Timing
    timing_version: int
    parts: dict[str, list[NoteEvent]]
    # Separated audio per part (also skipped ones): part -> file name.
    stems: dict[str, str] = field(default_factory=dict)
    drums: str | None = None  # file name
    skipped: list[SkippedPart] = field(default_factory=list)
    detected: list[DetectedInstrument] = field(default_factory=list)
    programs: dict[str, int] = field(default_factory=dict)  # GM program per part
    selection: list[str] = field(default_factory=list)  # parts on the sheet
    simplify: bool = True
    version: int = 0  # bumped per sheet build; busts the app's file caches
    # The part of the recording transcribed, [start, end] seconds (None: all
    # of it). mix.wav and every note time are relative to its start.
    clip: list[float] | None = None
    project: str | None = None  # its project's id
    clip_id: str | None = None  # the project's clip it transcribes
    analysis: str | None = None  # the analysis it followed, if any
    name: str = ""  # given by the user; empty: described by its settings
    isolator: str | None = None  # SAM Audio size, when isolating instruments
    muscriptor: str | None = None  # MuScriptor's size, when it transcribed
    # How each isolated cut was labelled to MuScriptor, when not "all".
    labels: dict[str, str] = field(default_factory=dict)
    # The user's own parts: part -> {"name", "prompt", "label"} (label None:
    # transcribed as any instrument). Other parts are presets.
    own_parts: dict[str, dict] = field(default_factory=dict)

    @property
    def catalogue(self) -> Catalogue:
        return Catalogue({p: (d["name"], d["label"]) for p, d in self.own_parts.items()})

    def to_json(self) -> dict:
        d = asdict(self)
        d["timing"] = self.timing.to_json()
        d.pop("id")  # it's the folder name
        return d

    @classmethod
    def from_json(cls, job_id: str, d: dict) -> "Job":
        """Also reads jobs saved by older versions (URLs instead of file
        names, a `separated` flag instead of `separation`)."""
        name = lambda url: url.split("?")[0].rsplit("/", 1)[-1] if url else None  # noqa: E731
        stems = d.get("stems") or {p: name(u) for p, u in d.get("originals", {}).items() if u}
        for s in d.get("skipped", []):
            if s.get("original"):
                stems.setdefault(s["id"], name(s["original"]))
        return cls(
            id=job_id,
            title=d["title"],
            created=d["created"],
            duration=d.get("duration") or 0.0,
            engine=d["engine"],
            separation=d.get("separation") or ("stems" if d.get("separated") else "none"),
            fast=d.get("fast", False),
            hints=d.get("hints", []),
            timing=Timing.from_json(d["timing"]),
            timing_version=d.get("timing_version", 1),
            parts=d["parts"],
            stems=stems,
            drums=name(d.get("drums")),
            skipped=[SkippedPart(s["id"], s["reason"]) for s in d.get("skipped", [])],
            detected=[
                DetectedInstrument(x["id"], x["share"], x.get("seconds", 0.0), x.get("peak", 0.0))
                for x in d.get("detected", [])
            ],
            programs=d.get("programs", {}),
            selection=d.get("selection", list(d["parts"])),
            simplify=d.get("simplify", True),
            version=d.get("version", 0),
            clip=d.get("clip"),
            project=d.get("project"),
            clip_id=d.get("clip_id"),
            analysis=d.get("analysis"),
            name=d.get("name", ""),
            # Before the choice, isolating always used SAM Audio large.
            labels=d.get("labels", {}),
            own_parts=d.get("own_parts", {}),
            # Before the choice, MuScriptor was always large.
            muscriptor=d["muscriptor"] if "muscriptor" in d
            else ("large" if d["engine"] == "muscriptor" else None),
            isolator=d["isolator"] if "isolator" in d
            else ("large" if d.get("separation") == "instruments" else None),
        )


class JobStore:
    def __init__(self, root: Path):
        self.root = root
        root.mkdir(parents=True, exist_ok=True)

    # ------------------------------------------------------------- folders

    def create(self) -> str:
        """A new, empty job folder; returns its id."""
        job_id = uuid.uuid4().hex[:12]
        (self.root / job_id).mkdir()
        return job_id

    def discard(self, job_id: str) -> None:
        """Removes a job folder, finished or not."""
        shutil.rmtree(self.root / job_id, ignore_errors=True)

    def _dir(self, job_id: str) -> Path:
        d = self.root / job_id
        if not _ID.fullmatch(job_id) or not (d / "job.json").exists():
            raise JobNotFound(job_id)
        return d

    def path(self, job_id: str, name: str) -> Path:
        return self.root / job_id / name

    @staticmethod
    def url(job_id: str, name: str, version: int | None = None) -> str:
        """Where the app downloads a job's file; `version` busts its cache
        when the file is regenerated."""
        return f"/files/{job_id}/{name}" + (f"?v={version}" if version else "")

    # ---------------------------------------------------------------- jobs

    def file(self, job_id: str, name: str) -> Path:
        """An existing file of a saved job (never outside its folder)."""
        path = self._dir(job_id) / name
        if "/" in name or name.startswith(".") or not path.is_file():
            raise JobNotFound(name)
        return path

    def load(self, job_id: str) -> Job:
        d = self._dir(job_id)
        return Job.from_json(job_id, json.loads((d / "job.json").read_text()))

    def save(self, job: Job) -> None:
        self.path(job.id, "job.json").write_text(json.dumps(job.to_json()))

    def all(self) -> list[Job]:
        """Every saved job, newest first (unfinished folders are skipped)."""
        jobs = [
            Job.from_json(d.name, json.loads((d / "job.json").read_text()))
            for d in self.root.iterdir()
            if _ID.fullmatch(d.name) and (d / "job.json").exists()
        ]
        return sorted(jobs, key=lambda j: j.created, reverse=True)

    def delete(self, job_id: str) -> None:
        shutil.rmtree(self._dir(job_id))

    def prune(self, max_age_s: float = 86400) -> None:
        """Removes folders that never became a job (crashed runs) once
        they're older than `max_age_s`."""
        now = time.time()
        for d in self.root.iterdir():
            if (
                _ID.fullmatch(d.name)
                and not (d / "job.json").exists()
                and now - d.stat().st_mtime > max_age_s
            ):
                shutil.rmtree(d, ignore_errors=True)

    # --------------------------------------------------------------- files

    def input(self, job_id: str) -> Path | None:
        return next((self.root / job_id).glob("input.*"), None)

    def write_audio(self, job_id: str, name: str, audio: np.ndarray) -> str:
        write_wav(self.path(job_id, name), audio)
        return name

    def read_audio(self, job_id: str, name: str) -> np.ndarray | None:
        path = self.path(job_id, name)
        return read_wav(path) if path.exists() else None

    def load_sheet(self, job_id: str) -> dict | None:
        path = self._dir(job_id) / "sheet.json"
        return json.loads(path.read_text()) if path.exists() else None

    def save_sheet(self, job_id: str, sheet: dict) -> None:
        self.path(job_id, "sheet.json").write_text(json.dumps(sheet))


def new_job(job_id: str, title: str, **fields) -> Job:
    return Job(id=job_id, title=title, created=time.time(),
               timing_version=TIMING_VERSION, **fields)

"""Projects: one per recording, under OUTPUT/projects/<id>/.

  input.<ext>     the uploaded recording
  recording.wav   it decoded (what the app plays and every clip is cut from)
  project.json    title, waveform, and its clips and analyses

A project has many clips (parts of the recording, the whole of it
included), many analyses and many transcriptions. Each analysis and each
transcription is of one clip; a transcription may say which analysis it
followed. Transcriptions are jobs (see jobs.py): they hold notes, audio and
versions, and point back with `project`, `clip_id` and `analysis`.
"""

import json
import re
import shutil
import threading
import time
import uuid
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import BinaryIO

_ID = re.compile(r"[0-9a-f]{12}")
RECORDING = "recording.wav"
SAME_CLIP_S = 0.05  # a clip this close to an existing one is that clip


class ProjectNotFound(Exception):
    pass


@dataclass
class Clip:
    id: str
    start: float  # seconds into the recording
    end: float
    name: str = ""
    created: float = 0.0


@dataclass
class AnalysisRecord:
    id: str
    clip: str  # Clip.id
    # What analyze found: {detected, suggested, styles, style, recommended}.
    detection: dict
    name: str = ""
    created: float = 0.0
    detector: str = "large"  # the PE-A-Frame size that heard it


@dataclass
class Project:
    id: str
    title: str
    created: float
    duration: float  # seconds
    peaks: list[float]  # the waveform, for drawing it
    clips: list[Clip] = field(default_factory=list)
    analyses: list[AnalysisRecord] = field(default_factory=list)

    def clip(self, clip_id: str) -> Clip:
        found = next((c for c in self.clips if c.id == clip_id), None)
        if found is None:
            raise ProjectNotFound(f"No clip {clip_id}")
        return found

    def analysis(self, analysis_id: str) -> AnalysisRecord:
        found = next((a for a in self.analyses if a.id == analysis_id), None)
        if found is None:
            raise ProjectNotFound(f"No analysis {analysis_id}")
        return found

    def find_clip(self, start: float, end: float) -> Clip | None:
        return next(
            (c for c in self.clips
             if abs(c.start - start) <= SAME_CLIP_S and abs(c.end - end) <= SAME_CLIP_S),
            None,
        )

    def is_whole(self, clip: Clip) -> bool:
        return clip.start <= SAME_CLIP_S and clip.end >= self.duration - SAME_CLIP_S

    def to_json(self) -> dict:
        d = asdict(self)
        d.pop("id")  # it's the folder name
        return d

    @classmethod
    def from_json(cls, project_id: str, d: dict) -> "Project":
        return cls(
            id=project_id,
            title=d["title"],
            created=d["created"],
            duration=d["duration"],
            peaks=d.get("peaks", []),
            clips=[Clip(**c) for c in d.get("clips", [])],
            analyses=[AnalysisRecord(**a) for a in d.get("analyses", [])],
        )


def new_sub_id() -> str:
    return uuid.uuid4().hex[:8]


class ProjectStore:
    """Changes go through `update`, which holds a lock while it reads,
    changes and writes a project: an analysis finishing while the user
    renames a clip must not lose either."""

    def __init__(self, root: Path):
        self.root = root
        root.mkdir(parents=True, exist_ok=True)
        self._lock = threading.RLock()

    def _dir(self, project_id: str) -> Path:
        d = self.root / project_id
        if not _ID.fullmatch(project_id) or not (d / "project.json").exists():
            raise ProjectNotFound(project_id)
        return d

    def create(self) -> str:
        """A new, empty project folder (it's a project once saved)."""
        project_id = uuid.uuid4().hex[:12]
        (self.root / project_id).mkdir()
        return project_id

    def discard(self, project_id: str) -> None:
        shutil.rmtree(self.root / project_id, ignore_errors=True)

    def path(self, project_id: str, name: str) -> Path:
        return self.root / project_id / name

    @staticmethod
    def url(project_id: str, name: str) -> str:
        return f"/projects/{project_id}/files/{name}"

    def file(self, project_id: str, name: str) -> Path:
        """An existing file of a project (never outside its folder)."""
        path = self._dir(project_id) / name
        if "/" in name or name.startswith(".") or not path.is_file():
            raise ProjectNotFound(name)
        return path

    def save_input(self, project_id: str, data: BinaryIO, suffix: str) -> Path:
        path = self.path(project_id, f"input{suffix}")
        with path.open("wb") as f:
            shutil.copyfileobj(data, f)
        return path

    def input(self, project_id: str) -> Path | None:
        return next((self.root / project_id).glob("input.*"), None)

    def load(self, project_id: str) -> Project:
        d = self._dir(project_id)
        return Project.from_json(project_id, json.loads((d / "project.json").read_text()))

    def save(self, project: Project) -> None:
        with self._lock:
            path = self.path(project.id, "project.json")
            tmp = path.with_suffix(".tmp")
            tmp.write_text(json.dumps(project.to_json()))
            tmp.replace(path)

    def update(self, project_id: str, change) -> Project:
        """Loads, applies `change(project)` and saves, atomically."""
        with self._lock:
            project = self.load(project_id)
            change(project)
            self.save(project)
            return project

    def all(self) -> list[Project]:
        """Every project, newest first."""
        projects = [
            Project.from_json(d.name, json.loads((d / "project.json").read_text()))
            for d in self.root.iterdir()
            if _ID.fullmatch(d.name) and (d / "project.json").exists()
        ]
        return sorted(projects, key=lambda p: p.created, reverse=True)

    def delete(self, project_id: str) -> None:
        shutil.rmtree(self._dir(project_id))

    def prune(self, max_age_s: float = 3600) -> None:
        """Removes folders that never became a project (a failed upload)."""
        now = time.time()
        for d in self.root.iterdir():
            if (
                _ID.fullmatch(d.name)
                and not (d / "project.json").exists()
                and now - d.stat().st_mtime > max_age_s
            ):
                shutil.rmtree(d, ignore_errors=True)

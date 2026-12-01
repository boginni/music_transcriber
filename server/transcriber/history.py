"""A job's editing history: every version of its notes.

  <id>/versions/index.json   {"current": 3, "versions": [{id, step, created,
                              parent, notes: {part: count}, changed:
                              {part: change in notes}}, ...]}
  <id>/versions/0003.json    that version's notes: {part: [note, ...]}

Version 1 is the transcription as the AI wrote it. Each post-processing step
(steps.py) adds a version whose parent is the current one. Restoring makes an
older version current; a step run from there starts a new branch (its
parent says where it came from), so nothing is ever lost.
"""

import json
import time
from dataclasses import asdict, dataclass, field

from .audio.engines import NoteEvent
from .jobs import JobStore

Parts = dict[str, list[NoteEvent]]

TRANSCRIPTION = "transcription"  # version 1's step


@dataclass
class Version:
    id: int
    step: str  # a steps.STEPS id, or "transcription"
    created: float
    parent: int | None
    notes: dict[str, int]  # per part
    changed: dict[str, int] = field(default_factory=dict)  # vs the parent


@dataclass
class History:
    current: int
    versions: list[Version]

    def to_json(self) -> dict:
        return {"current": self.current, "versions": [asdict(v) for v in self.versions]}

    def version(self, version_id: int) -> Version:
        found = next((v for v in self.versions if v.id == version_id), None)
        if found is None:
            raise KeyError(version_id)
        return found


class HistoryStore:
    def __init__(self, store: JobStore):
        self.store = store

    def _dir(self, job_id: str):
        return self.store.path(job_id, "versions")

    def load(self, job_id: str) -> History | None:
        index = self._dir(job_id) / "index.json"
        if not index.exists():
            return None
        d = json.loads(index.read_text())
        return History(d["current"], [Version(**v) for v in d["versions"]])

    def _save(self, job_id: str, history: History) -> None:
        (self._dir(job_id) / "index.json").write_text(json.dumps(history.to_json()))

    def notes(self, job_id: str, version_id: int) -> Parts:
        return json.loads((self._dir(job_id) / f"{version_id:04d}.json").read_text())

    def start(self, job_id: str, parts: Parts) -> History:
        """Version 1: the transcription."""
        self._dir(job_id).mkdir(exist_ok=True)
        history = History(1, [])
        self._write(job_id, history, TRANSCRIPTION, parts, parent=None)
        return history

    def ensure(self, job_id: str, parts: Parts) -> History:
        """The job's history, started from its notes if it has none yet
        (jobs saved before there was history)."""
        return self.load(job_id) or self.start(job_id, parts)

    def add(self, job_id: str, history: History, step: str, parts: Parts) -> Version:
        """A new version from the current one; it becomes current."""
        return self._write(job_id, history, step, parts, parent=history.current)

    def restore(self, job_id: str, history: History, version_id: int) -> Parts:
        history.version(version_id)  # KeyError if unknown
        history.current = version_id
        self._save(job_id, history)
        return self.notes(job_id, version_id)

    def _write(
        self, job_id: str, history: History, step: str, parts: Parts, parent: int | None
    ) -> Version:
        version_id = max((v.id for v in history.versions), default=0) + 1
        (self._dir(job_id) / f"{version_id:04d}.json").write_text(json.dumps(parts))
        before = self.notes(job_id, parent) if parent else {}
        notes = {p: len(n) for p, n in parts.items()}
        version = Version(
            id=version_id,
            step=step,
            created=time.time(),
            parent=parent,
            notes=notes,
            changed={
                p: notes.get(p, 0) - len(before.get(p, []))
                for p in set(notes) | set(before)
                if parent and notes.get(p, 0) != len(before.get(p, []))
            },
        )
        history.versions.append(version)
        history.current = version_id
        self._save(job_id, history)
        return version

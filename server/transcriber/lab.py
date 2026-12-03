"""The SAM description lab (docs/sam-description-lab.md): cut a clip of a
project's recording with SAM Audio using any text descriptions, measure the
cuts, and keep the user's rating and notes for each.

The cuts form a tree: each comes from the clip or from another cut (its
parent), by an operation: a SAM description, or Demucs removing the drums.
So "without drums" can be the source of SAM cuts, and every version, however
deep, stays time-aligned with the original clip to compare against.

An experiment lives in output/lab/<id>/: experiment.json, clip.wav, and one
<cut id>.wav per extracted cut.
"""

import json
import re
import shutil
import threading
import time
import uuid
from collections.abc import Callable
from dataclasses import asdict, dataclass, field
from pathlib import Path

import numpy as np
import torch

from .audio.io import read_wav, write_wav
from .audio.models import NotEnoughGpuMemory, gpu_lock
from .config import SR
from .progress import Cancelled, Step, progress
from .projects import RECORDING, ProjectStore

_ID = re.compile(r"[0-9a-f]{8,12}")
CLIP = "clip.wav"
MAX_CLIP_S = 300  # 5 min: a lab clip is for listening tests

# Energy bands a cut is measured in (Hz): low end, body, crunch / presence,
# air.
BANDS = [(40, 250), (250, 1000), (1000, 4000), (4000, 10000)]


class LabNotFound(Exception):
    pass


class InvalidLabRequest(Exception):
    pass


@dataclass
class Cut:
    id: str
    description: str  # what SAM looks for (op "sam"); a label otherwise
    status: str = "pending"  # pending | done | failed
    parent: str | None = None  # the cut it's made from; None: the clip
    op: str = "sam"  # sam | remove_drums
    error: str = ""
    rating: int = 0  # 1..5; 0: not rated
    notes: str = ""
    seconds: float = 0.0  # extraction time
    # level_db (vs the clip), bands (% of the clip's energy per band),
    # closest {id, description, correlation}: the most similar other cut.
    metrics: dict | None = None


@dataclass
class Experiment:
    id: str
    name: str
    project_id: str
    project_title: str
    start: float
    end: float
    isolator: str
    created: float
    cuts: list[Cut] = field(default_factory=list)

    def cut(self, cut_id: str) -> Cut:
        found = next((c for c in self.cuts if c.id == cut_id), None)
        if found is None:
            raise LabNotFound(f"No cut {cut_id}")
        return found

    @classmethod
    def from_json(cls, d: dict) -> "Experiment":
        return cls(**{**d, "cuts": [Cut(**c) for c in d["cuts"]]})


def _descriptions(text: str) -> list[str]:
    """One per line; blanks and repeats dropped."""
    seen: list[str] = []
    for line in text.splitlines():
        line = " ".join(line.split())
        if line and line not in seen:
            seen.append(line)
    return seen


def _band_energy(x: np.ndarray) -> np.ndarray:
    spectrum = np.abs(np.fft.rfft(x)) ** 2
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    return np.array([spectrum[(freqs >= lo) & (freqs < hi)].sum() for lo, hi in BANDS])


def measure(clip: np.ndarray, cuts: dict[str, tuple[str, np.ndarray]]) -> dict[str, dict]:
    """Each cut (id -> (description, stereo audio)) against the clip and the
    other cuts."""
    mono_clip = clip.mean(0)
    clip_rms = float(np.sqrt(np.mean(mono_clip**2))) + 1e-12
    clip_bands = _band_energy(mono_clip) + 1e-12
    monos = {i: a.mean(0)[: len(mono_clip)] for i, (_, a) in cuts.items()}
    out = {}
    for i, x in monos.items():
        rms = float(np.sqrt(np.mean(x**2))) + 1e-12
        closest = None
        for j, y in monos.items():
            if j == i or not y.std() or not x.std():
                continue
            n = min(len(x), len(y))
            r = float(np.corrcoef(x[:n], y[:n])[0, 1])
            if closest is None or r > closest["correlation"]:
                closest = {"id": j, "description": cuts[j][0], "correlation": round(r, 3)}
        out[i] = {
            "level_db": round(20 * np.log10(rms / clip_rms), 1),
            "bands": [round(float(v), 1) for v in 100 * _band_energy(x) / clip_bands],
            "closest": closest,
        }
    return out


def _in_order(cuts: list[Cut]) -> list[Cut]:
    """Parents before their children (a parent not in `cuts` is done)."""
    ids = {c.id for c in cuts}
    out: list[Cut] = []
    placed: set[str] = set()
    while len(out) < len(cuts):
        ready = [
            c for c in cuts
            if c.id not in placed and (c.parent is None or c.parent not in ids or c.parent in placed)
        ]
        if not ready:  # a cycle can't happen, but never loop forever
            ready = [c for c in cuts if c.id not in placed]
        out += ready
        placed.update(c.id for c in ready)
    return out


class LabStore:
    def __init__(self, root: Path):
        self.root = root
        root.mkdir(parents=True, exist_ok=True)
        self._lock = threading.RLock()

    def _dir(self, exp_id: str) -> Path:
        d = self.root / exp_id
        if not _ID.fullmatch(exp_id) or not (d / "experiment.json").exists():
            raise LabNotFound(exp_id)
        return d

    def path(self, exp_id: str, name: str) -> Path:
        return self.root / exp_id / name

    def file(self, exp_id: str, name: str) -> Path:
        path = self._dir(exp_id) / name
        if "/" in name or name.startswith(".") or not path.is_file():
            raise LabNotFound(name)
        return path

    def load(self, exp_id: str) -> Experiment:
        return Experiment.from_json(json.loads((self._dir(exp_id) / "experiment.json").read_text()))

    def save(self, exp: Experiment) -> None:
        with self._lock:
            d = self.root / exp.id
            d.mkdir(exist_ok=True)
            tmp = d / "experiment.json.tmp"
            tmp.write_text(json.dumps(asdict(exp), indent=1))
            tmp.replace(d / "experiment.json")

    def update(self, exp_id: str, change: Callable[[Experiment], None]) -> Experiment:
        with self._lock:
            exp = self.load(exp_id)
            change(exp)
            self.save(exp)
            return exp

    def all(self) -> list[Experiment]:
        found = []
        for d in self.root.iterdir():
            try:
                found.append(self.load(d.name))
            except (LabNotFound, ValueError, KeyError, TypeError):
                continue
        return sorted(found, key=lambda e: -e.created)

    def delete(self, exp_id: str) -> None:
        shutil.rmtree(self._dir(exp_id))


Isolate = Callable[[np.ndarray, str, str], np.ndarray]
RemoveDrums = Callable[[np.ndarray], np.ndarray]

OPS = ("sam", "remove_drums")
DRUMLESS = "Without drums (Demucs)"


def remove_drums(audio: np.ndarray) -> np.ndarray:
    """`audio` minus Demucs' drums stem: everything but the drum kit."""
    from .audio.stems import separate

    drums = separate(audio)["drums"]
    return (audio - drums[:, : audio.shape[1]]).astype(np.float32)


class LabService:
    def __init__(
        self,
        store: LabStore,
        projects: ProjectStore,
        isolate: Isolate | None = None,
        unload_when_idle: Callable[[], None] | None = None,
        drumless: RemoveDrums = remove_drums,
    ):
        self.store = store
        self.projects = projects
        if isolate is None:
            from .audio.instruments import isolate_text

            isolate = isolate_text
        if unload_when_idle is None:
            from .audio.models import models

            unload_when_idle = models.unload_when_idle
        self._isolate = isolate
        self._drumless = drumless
        self._unload_when_idle = unload_when_idle

    def _json(self, exp: Experiment) -> dict:
        d = asdict(exp)
        d["clip_url"] = f"/lab/{exp.id}/files/{CLIP}"
        for c in d["cuts"]:
            c["url"] = f"/lab/{exp.id}/files/{c['id']}.wav" if c["status"] == "done" else None
        return d

    def list(self) -> list[dict]:
        return [
            {
                "id": e.id,
                "name": e.name,
                "project_title": e.project_title,
                "start": e.start,
                "end": e.end,
                "isolator": e.isolator,
                "created": e.created,
                "cuts": len(e.cuts),
                "done": sum(c.status == "done" for c in e.cuts),
                "rated": sum(c.rating > 0 for c in e.cuts),
            }
            for e in self.store.all()
        ]

    def get(self, exp_id: str) -> dict:
        return self._json(self.store.load(exp_id))

    def create(
        self, project_id: str, start: float, end: float, name: str, isolator: str, descriptions: str
    ) -> dict:
        project = self.projects.load(project_id)
        start = max(0.0, start)
        end = min(end, project.duration)
        if end - start < 1:
            raise InvalidLabRequest("The clip must be at least 1 s long")
        if end - start > MAX_CLIP_S:
            raise InvalidLabRequest(f"The clip can be at most {MAX_CLIP_S} s long")
        mix = read_wav(self.projects.path(project_id, RECORDING))
        exp = Experiment(
            id=uuid.uuid4().hex[:12],
            name=name.strip() or f"{project.title} {start:.0f}–{end:.0f} s",
            project_id=project_id,
            project_title=project.title,
            start=start,
            end=end,
            isolator=isolator,
            created=time.time(),
            cuts=[Cut(uuid.uuid4().hex[:8], d) for d in _descriptions(descriptions)],
        )
        (self.store.root / exp.id).mkdir()
        write_wav(self.store.path(exp.id, CLIP), mix[:, round(start * SR): round(end * SR)])
        self.store.save(exp)
        return self._json(exp)

    def rename(self, exp_id: str, name: str) -> dict:
        def change(e: Experiment) -> None:
            e.name = name.strip() or e.name

        return self._json(self.store.update(exp_id, change))

    def delete(self, exp_id: str) -> None:
        self.store.delete(exp_id)

    def add_cuts(
        self, exp_id: str, descriptions: str = "", parent: str | None = None, op: str = "sam"
    ) -> dict:
        """New cuts of the clip (`parent` None) or of a cut: one per SAM
        description, or (op "remove_drums") the parent without its drums."""
        if op not in OPS:
            raise InvalidLabRequest(f"Unknown operation {op!r}: use {', '.join(OPS)}")
        wanted = [DRUMLESS] if op == "remove_drums" else _descriptions(descriptions)
        if not wanted:
            raise InvalidLabRequest("Nothing to add")

        def change(e: Experiment) -> None:
            if parent is not None:
                e.cut(parent)  # LabNotFound if unknown
            have = {(c.parent, c.op, c.description) for c in e.cuts}
            e.cuts += [
                Cut(uuid.uuid4().hex[:8], d, parent=parent, op=op)
                for d in wanted
                if (parent, op, d) not in have
            ]

        return self._json(self.store.update(exp_id, change))

    def rate(self, exp_id: str, cut_id: str, rating: int | None, notes: str | None) -> dict:
        if rating is not None and not 0 <= rating <= 5:
            raise InvalidLabRequest("A rating is 1 to 5 (0: none)")

        def change(e: Experiment) -> None:
            cut = e.cut(cut_id)
            if rating is not None:
                cut.rating = rating
            if notes is not None:
                cut.notes = notes

        return self._json(self.store.update(exp_id, change))

    def delete_cut(self, exp_id: str, cut_id: str) -> dict:
        """The cut and everything made from it."""
        gone: set[str] = set()

        def change(e: Experiment) -> None:
            gone.add(e.cut(cut_id).id)
            grew = True
            while grew:
                more = {c.id for c in e.cuts if c.parent in gone} - gone
                gone.update(more)
                grew = bool(more)
            e.cuts = [c for c in e.cuts if c.id not in gone]

        exp = self.store.update(exp_id, change)
        for i in gone:
            self.store.path(exp_id, f"{i}.wav").unlink(missing_ok=True)
        self._remeasure(exp)
        return self._json(exp)

    def run(self, exp_id: str) -> dict:
        """Extracts every cut not done yet (one GPU task: progress and
        cancel like a transcription). Cuts finished before a cancel are
        kept."""
        exp = self.store.load(exp_id)
        todo = _in_order([c for c in exp.cuts if c.status != "done"])
        if not todo:
            return self._json(exp)
        clip = read_wav(self.store.path(exp_id, CLIP))
        done = {c.id for c in exp.cuts if c.status == "done"}
        progress.begin(f"Lab: {exp.name}", [Step("isolate", c.description) for c in todo])
        try:
            with gpu_lock:
                for cut in todo:
                    progress.step("isolate", cut.description)
                    if cut.parent is not None and cut.parent not in done:
                        self._set(exp_id, cut.id, status="failed", error="Its source failed")
                        continue
                    source = (
                        clip if cut.parent is None
                        else read_wav(self.store.path(exp_id, f"{cut.parent}.wav"))
                    )
                    t0 = time.perf_counter()
                    try:
                        audio = (
                            self._drumless(source) if cut.op == "remove_drums"
                            else self._isolate(source, cut.description, exp.isolator)
                        )
                    except torch.OutOfMemoryError as e:
                        raise NotEnoughGpuMemory(
                            "Ran out of GPU memory. Close other apps using the GPU and retry."
                        ) from e
                    except Cancelled:
                        raise
                    except Exception as e:  # noqa: BLE001 - one bad cut must not stop the rest
                        self._set(exp_id, cut.id, status="failed", error=str(e))
                        continue
                    write_wav(self.store.path(exp_id, f"{cut.id}.wav"), audio)
                    done.add(cut.id)
                    self._set(
                        exp_id, cut.id, status="done", error="",
                        seconds=round(time.perf_counter() - t0, 1),
                    )
        finally:
            progress.end()
            self._unload_when_idle()
            self._remeasure(self.store.load(exp_id))
        return self.get(exp_id)

    def _set(self, exp_id: str, cut_id: str, **values) -> None:
        def change(e: Experiment) -> None:
            cut = next((c for c in e.cuts if c.id == cut_id), None)
            if cut is not None:  # deleted meanwhile
                for k, v in values.items():
                    setattr(cut, k, v)

        self.store.update(exp_id, change)

    def _remeasure(self, exp: Experiment) -> None:
        done = {c.id: c for c in exp.cuts if c.status == "done"}
        if not done:
            return
        clip = read_wav(self.store.path(exp.id, CLIP))
        metrics = measure(
            clip,
            {i: (c.description, read_wav(self.store.path(exp.id, f"{i}.wav"))) for i, c in done.items()},
        )

        def change(e: Experiment) -> None:
            for c in e.cuts:
                c.metrics = metrics.get(c.id) if c.status == "done" else None

        self.store.update(exp.id, change)

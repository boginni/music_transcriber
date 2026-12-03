"""Post-processing steps a user runs on a job's notes, each saved as a new
version (history.py). A step takes the current notes and the job's audio and
returns new notes; it never needs the AI models that transcribed them (a
model that improves scores could be one later).
"""

from collections.abc import Callable
from dataclasses import dataclass

from .audio.cleanup import Spectrum, doubled_notes, merge_restrikes, quiet_notes, stray_notes
from .history import Parts
from .jobs import Job, JobStore


@dataclass(frozen=True)
class Setting:
    """The one number a step is run with, chosen before running it."""

    label: str
    unit: str
    min: float
    max: float
    default: float
    step: float

    def clamp(self, value: float | None) -> float:
        return self.default if value is None else min(max(value, self.min), self.max)

    def to_json(self) -> dict:
        return {
            "label": self.label,
            "unit": self.unit,
            "min": self.min,
            "max": self.max,
            "default": self.default,
            "step": self.step,
        }


@dataclass(frozen=True)
class Step:
    name: str
    description: str
    # The notes, and the setting's value (None for a step without one).
    run: Callable[[Job, JobStore, Parts, float | None], Parts]
    setting: Setting | None = None


def _spectra(job: Job, store: JobStore, parts: Parts):
    """Each part's own audio (its isolated cut, or the recording) as a
    Spectrum, the recording's computed once."""
    whole = None
    for part, notes in parts.items():
        audio = store.read_audio(job.id, job.stems[part]) if part in job.stems else None
        if audio is None:
            if whole is None:
                whole = Spectrum(store.read_audio(job.id, "mix.wav"))
            yield part, notes, whole
        else:
            yield part, notes, Spectrum(audio)


def _without(notes: list, drop: set[int]) -> list:
    return [n for i, n in enumerate(notes) if i not in drop]


def _merge_restrikes(job: Job, store: JobStore, parts: Parts, _=None) -> Parts:
    out: Parts = {}
    for part, notes, spectrum in _spectra(job, store, parts):
        out[part], _ = merge_restrikes(notes, spectrum)
    return out


def _remove_quiet(job: Job, store: JobStore, parts: Parts, below_db: float | None) -> Parts:
    return {
        part: _without(notes, quiet_notes(notes, spectrum, below_db))
        for part, notes, spectrum in _spectra(job, store, parts)
    }


def _remove_strays(job: Job, store: JobStore, parts: Parts, octaves: float | None) -> Parts:
    return {p: _without(notes, stray_notes(notes, octaves)) for p, notes in parts.items()}


def _remove_doubled(job: Job, store: JobStore, parts: Parts, _=None) -> Parts:
    drop = doubled_notes(parts)
    return {
        p: [n for i, n in enumerate(notes) if i not in drop.get(p, ())]
        for p, notes in parts.items()
    }


STEPS: dict[str, Step] = {
    "merge_restrikes": Step(
        "Merge re-struck notes",
        "A note that ends and starts again at once, with no new attack in "
        "the audio, becomes one held note.",
        _merge_restrikes,
    ),
    "remove_doubled": Step(
        "Remove doubled notes",
        "A note two parts play at the same moment stays only in the part "
        "with more notes (isolated parts leak into each other).",
        _remove_doubled,
    ),
    "remove_quiet": Step(
        "Remove quiet notes",
        "Notes much quieter in their part's audio than its loud notes: in an "
        "isolated part, mostly other instruments leaking in.",
        _remove_quiet,
        Setting("Quieter than", "dB", 6, 60, 24, 1),
    ),
    "remove_strays": Step(
        "Remove stray octaves",
        "Notes far above or below where the part mostly plays (e.g. 3-4 "
        "octaves up): harmonics or noise detected as notes.",
        _remove_strays,
        Setting("Farther than", "octaves", 1, 4, 2, 0.5),
    ),
}

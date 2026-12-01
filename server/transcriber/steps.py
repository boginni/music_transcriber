"""Post-processing steps a user runs on a job's notes, each saved as a new
version (history.py). A step takes the current notes and the job's audio and
returns new notes; it never needs the AI models that transcribed them (a
model that improves scores could be one later).
"""

from collections.abc import Callable
from dataclasses import dataclass

from .audio.cleanup import Spectrum, doubled_notes, merge_restrikes
from .history import Parts
from .jobs import Job, JobStore


@dataclass(frozen=True)
class Step:
    name: str
    description: str
    run: Callable[[Job, JobStore, Parts], Parts]


def _merge_restrikes(job: Job, store: JobStore, parts: Parts) -> Parts:
    """In each part's own audio (its isolated cut, or the recording)."""
    whole = None
    out: Parts = {}
    for part, notes in parts.items():
        audio = store.read_audio(job.id, job.stems[part]) if part in job.stems else None
        if audio is None:
            if whole is None:
                whole = Spectrum(store.read_audio(job.id, "mix.wav"))
            spectrum = whole
        else:
            spectrum = Spectrum(audio)
        out[part], _ = merge_restrikes(notes, spectrum)
    return out


def _remove_doubled(job: Job, store: JobStore, parts: Parts) -> Parts:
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
}

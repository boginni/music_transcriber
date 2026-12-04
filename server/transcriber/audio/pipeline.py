"""Recording -> notes per part: the whole AI pipeline for one transcription.

  separation="none"         the engine hears the raw recording
  separation="stems"        Demucs' six fixed stems, each transcribed alone
  separation="instruments"  detect -> isolate -> transcribe each instrument
                            (see instruments.py); with `hints`, exactly
                            those are isolated (the user chose them from a
                            detection, see service.detect_*)

A part is a Demucs stem ("vocals", "piano", ...) or a MuScriptor instrument
label ("acoustic_piano", "flutes", ...); see notation/parts.py.
"""

from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Literal

import numpy as np

from ..config import SR
from ..notation.parts import spec_for
from ..progress import Step, progress
from . import engines, instruments, stems
from .cleanup import Spectrum, own_notes
from .engines import NoteEvent
from .instruments import Detection
from .io import rms
from .models import free_cache, gpu_lock
from .timing import Timing, detect_timing

Engine = Literal["muscriptor", "piano"]
Separation = Literal["none", "stems", "instruments"]
Isolator = Literal["large", "base", "small"]  # SAM Audio size
MuscriptorSize = Literal["large", "medium", "small"]
Detector = Literal["large", "base", "small"]  # PE-A-Frame size
# What MuScriptor is told when transcribing an isolated cut: every chosen
# instrument (leaked notes get their own label and are dropped), only the
# cut's own, or nothing (it labels freely; every note is the cut's).
Labels = Literal["all", "own", "none"]
LABEL_MODES: tuple[Labels, ...] = ("all", "own", "none")

MIN_PART_NOTES = 12  # fewer than this is noise, not a part
MIN_STEM_RMS_RATIO = 0.06  # separated audio quieter than this vs. the mix is bleed

# Doubling check (separation="instruments"), after the cut check in
# instruments.sounds_like: a phantom instrument's part repeats another part's
# notes: when this share of its notes start within
# DOUBLE_ONSET_S of a note of the same pitch in a bigger part, it's dropped.
# (Separated tracks shift onsets by up to ~0.1 s: a phantom cello cut from a
# solo piano repeated 32% of the piano's notes within 0.05 s, 66% within 0.1.)
DOUBLE_SHARE = 0.6
DOUBLE_ONSET_S = 0.1

# Roughly how long each step takes per second of audio on an RTX 5070 Ti
# (measured on a 151 s song), for the progress bar's weights and estimates.
RATE = {
    "beats": 0.02,
    "detect": 0.02,
    "isolate": 0.22,  # SAM Audio large, per instrument
    "verify": 0.03,
    "separate": 0.1,  # Demucs, all stems at once
    "transcribe": 0.15,  # MuScriptor, per part (fast: ~0.06)
    "piano": 0.03,
}
MODEL_LOAD_S = {"detector": 15.0, "isolator": 30.0, "muscriptor": 10.0}


def estimate_raw_seconds(duration: float, fast: bool = False) -> float:
    """Transcribing the raw recording (separation="none", MuScriptor)."""
    rate = 0.06 if fast else RATE["transcribe"]
    return MODEL_LOAD_S["muscriptor"] + duration * (RATE["beats"] + rate)


def estimate_stems_seconds(duration: float, fast: bool = False) -> float:
    """Demucs, then up to five stems transcribed (MuScriptor)."""
    rate = 0.06 if fast else RATE["transcribe"]
    return 5 + MODEL_LOAD_S["muscriptor"] + duration * (
        RATE["beats"] + RATE["separate"] + 5 * rate
    )


def estimate_seconds(duration: float, pitched: int, drums: bool, fast: bool = False) -> float:
    """How long isolating and transcribing these instruments takes
    (separation="instruments", MuScriptor): shown before the user confirms."""
    isolations = pitched + int(drums)
    transcriptions = pitched + int(drums)
    rate = 0.06 if fast else RATE["transcribe"]
    return (
        sum(MODEL_LOAD_S.values())
        + duration * (RATE["beats"] + isolations * RATE["isolate"] + transcriptions * rate)
    )


@dataclass(frozen=True)
class PartRequest:
    """A part the user describes (separation="instruments"). SAM Audio
    cuts out whatever matches `prompt` (any text, not only instruments);
    MuScriptor transcribes the cut as `label`, or with None as any
    instrument, every note it finds being the part's."""

    id: str
    name: str
    prompt: str
    label: str | None


@dataclass(frozen=True)
class Options:
    engine: Engine = "muscriptor"
    separation: Separation = "none"
    fast: bool = False  # MuScriptor: batch chunks, ~2.5x faster
    # MuScriptor labels the song has: looked for on the raw recording, or
    # cut out instead of detected with separation="instruments".
    hints: tuple[str, ...] = ()
    isolator: Isolator = "large"  # separation="instruments": SAM Audio size
    muscriptor: MuscriptorSize = "large"  # engine="muscriptor": its size
    # separation="instruments": per instrument, how its cut is labelled
    # (missing: "all").
    labels: tuple[tuple[str, Labels], ...] = ()
    # The user's own parts among `hints`; the others are presets: their id
    # is the MuScriptor label and SAM Audio gets the preset's description.
    parts: tuple[PartRequest, ...] = ()

    def labels_for(self, part: str) -> Labels:
        return dict(self.labels).get(part, "all")

    def request(self, part: str) -> PartRequest:
        for r in self.parts:
            if r.id == part:
                return r
        prompt = instruments.PROMPTS.get(part, part.replace("_", " "))
        return PartRequest(part, spec_for(part).name, prompt, part)


@dataclass
class Skipped:
    id: str
    reason: str


@dataclass
class Transcription:
    timing: Timing
    parts: dict[str, list[NoteEvent]]
    # The separated audio of each part (also skipped ones), by part id.
    audio: dict[str, np.ndarray] = field(default_factory=dict)
    drums: np.ndarray | None = None  # separated drums, for playback only
    skipped: list[Skipped] = field(default_factory=list)
    detected: list[Detection] = field(default_factory=list)


Log = Callable[[str], None]


class NoNotesFound(Exception):
    pass


def transcribe(mix: np.ndarray, options: Options, log: Log = print) -> Transcription:
    """Runs the models on `mix` (stereo SR). Holds the GPU for the duration.
    Reports its steps to `progress` (the caller begins and ends the task)."""
    with gpu_lock:
        try:
            progress.plan(_plan(mix.shape[1] / SR, options))
            progress.step("beats")
            timing = detect_timing(mix)
            log(f"beats: {timing.bpm:.1f} BPM, {timing.beats_per_bar}/4")
            result = Transcription(timing, {})
            match options.separation:
                case "instruments":
                    _by_instrument(mix, options, result, log)
                case "stems":
                    _by_stem(mix, options, result, log)
                case _:
                    _raw(mix, options, result, log)
        finally:
            free_cache()

    for p in list(result.parts):
        if len(result.parts[p]) < MIN_PART_NOTES:
            result.skipped.append(Skipped(p, "too few notes"))
            del result.parts[p]
    # Phantom instruments repeat a real one's notes; the ones the user chose
    # are kept even when they double another part (a piano and a synth often
    # play the same chords).
    if options.separation == "instruments" and not options.hints:
        pitched = {p: n for p, n in result.parts.items() if p != engines.DRUMS}
        for part, of in find_doubles(pitched).items():
            log(f"{part} repeats {of}: dropped")
            result.skipped.append(Skipped(part, f"repeats {of}"))
            del result.parts[part]
    if not result.parts:
        raise NoNotesFound("No notes found in this recording")
    return result


def _plan(duration: float, options: Options) -> list[Step]:
    """The steps the progress bar starts with (refined as parts are known)."""
    w = {k: v * duration for k, v in RATE.items()}
    engine = "piano" if options.engine == "piano" else "transcribe"
    steps = [Step("beats", None, w["beats"])]
    match options.separation:
        case "instruments" if options.hints:
            steps += [Step("isolate", h, w["isolate"]) for h in options.hints]
            steps += [
                Step("transcribe", h, w[engine])
                for h in options.hints
                if options.request(h).label != engines.DRUMS or options.engine != "piano"
            ]
        case "instruments":
            steps.append(Step("detect", None, w["detect"]))
        case "stems":
            steps.append(Step("separate", None, w["separate"]))
        case _:
            steps.append(Step("transcribe", None, w[engine]))
    return steps


def _transcribe_part(audio: np.ndarray, options: Options, part: str | None) -> list[NoteEvent]:
    """Everything the engine hears in a separated part is that part. Told
    which instrument it is (`part`), MuScriptor labels every note as it
    instead of guessing between similar ones."""
    if options.engine == "piano":
        return engines.piano_notes(audio)
    found = engines.muscriptor_notes(
        audio, options.fast, [part] if part else None, size=options.muscriptor
    )
    return [e for evs in found.values() for e in evs]


def _transcribe_cut(
    part: str, labels: list[str], options: Options, cuts: dict[str, np.ndarray], spectra: dict
) -> tuple[list[NoteEvent], int]:
    """An isolated instrument's notes, and how many leaked notes were dropped.

    A cut isn't clean: the other instruments leak into it (a guitar burst in
    the violin cut). Told only "violin", MuScriptor wrote the leak as violin
    notes. Told every chosen instrument, it labels most of the leak as what
    it is; its note starts also land closer to the attacks (measured on two
    violin cuts: within 50 ms of an attack 79-82% of notes, against 36-68%).
    It also mislabels real notes, though (on a 6-minute cut, 80 s of violin
    as guitar), so a note it gives to another instrument is only dropped
    when that instrument's cut is louder at its pitch (see own_notes).

    That's options.labels "all"; "own" tells it only `part`, "none" nothing,
    and every note it writes is `part`'s."""
    if options.engine == "piano":
        return engines.piano_notes(cuts[part]), 0
    own = options.request(part).label
    mode = options.labels_for(part) if own else "none"
    if mode != "all":
        # The cut is taken as all `part`, whatever MuScriptor calls a note.
        told = [own] if mode == "own" else None
        heard = engines.muscriptor_notes(cuts[part], options.fast, told, size=options.muscriptor)
        notes = [n for ns in heard.values() for n in ns]
        return sorted(notes, key=lambda n: (n["onset_time"], n["midi_note"])), 0
    # Each label's cut, to judge a note given to it: the first part with it
    # (two parts transcribed as one instrument share their label).
    cut_of = {own: part}
    for p in labels:
        if label := options.request(p).label:
            cut_of.setdefault(label, p)
    heard = engines.muscriptor_notes(cuts[part], options.fast, list(cut_of), size=options.muscriptor)

    def spectrum(label: str) -> Spectrum | None:
        p = cut_of.get(label)
        if p is None or p not in cuts:
            return None
        if p not in spectra:
            spectra[p] = Spectrum(cuts[p])
        return spectra[p]

    return own_notes(own, heard, spectrum)


def _raw(mix, options: Options, result: Transcription, log: Log) -> None:
    progress.step("transcribe")
    if options.engine == "piano":
        result.parts["piano"] = engines.piano_notes(mix)
    else:
        result.parts = engines.muscriptor_notes(
            mix, options.fast, list(options.hints) or None, size=options.muscriptor, drums=True
        )
    log(f"transcribe ({options.engine}, raw): {sorted(result.parts)}")


def _by_stem(mix, options: Options, result: Transcription, log: Log) -> None:
    progress.step("separate")
    separated = stems.separate(mix)
    log("demucs separation")
    result.drums = separated.pop("drums")
    mix_rms = rms(mix)
    duration = mix.shape[1] / SR
    progress.plan(
        [Step("transcribe", s, RATE["transcribe"] * duration) for s in [*separated, engines.DRUMS]]
    )
    for stem, audio in separated.items():
        result.audio[stem] = audio
        if rms(audio) / (mix_rms + 1e-8) < MIN_STEM_RMS_RATIO:
            result.skipped.append(Skipped(stem, "nearly silent"))
            continue
        progress.step("transcribe", stem)
        result.parts[stem] = _transcribe_part(audio, options, None)
        log(f"transcribe {stem}: {len(result.parts[stem])} notes")
    _transcribe_drums(result, options, mix_rms, log)


def _transcribe_drums(result: Transcription, options: Options, mix_rms: float, log: Log) -> None:
    """The separated drums' hits, on their own pass: the pitched parts are
    transcribed exactly as without them."""
    audio = result.drums
    if audio is None or options.engine == "piano":
        return
    if rms(audio) / (mix_rms + 1e-8) < MIN_STEM_RMS_RATIO:
        result.skipped.append(Skipped(engines.DRUMS, "nearly silent"))
        return
    progress.step("transcribe", engines.DRUMS)
    result.parts[engines.DRUMS] = engines.drum_hits(audio, options.fast, size=options.muscriptor)
    log(f"transcribe drums: {len(result.parts[engines.DRUMS])} hits")


def _by_instrument(mix, options: Options, result: Transcription, log: Log) -> None:
    duration = mix.shape[1] / SR
    hints = list(options.hints)
    if hints:
        # Chosen by the user (from a detection, or named): exactly these,
        # trusted, so no detection and no check of the cuts.
        found = [Detection(h, 0.0, 0.0, 0.0) for h in hints]
    else:
        progress.step("detect")
        found = instruments.detect(mix)
        progress.plan(
            [Step("isolate", d.id, RATE["isolate"] * duration) for d in found]
            + [Step("verify", d.id, RATE["verify"] * duration) for d in found if d.id != "drums"]
        )
    result.detected = found
    log(f"instruments: {[d.id for d in found]}")

    # All cuts first, then all transcriptions: SAM Audio and MuScriptor
    # don't fit in VRAM together, so each loads once per request.
    mix_rms = rms(mix)
    for d in found:
        progress.step("isolate", d.id)
        prompt = options.request(d.id).prompt
        audio = instruments.isolate_text(mix, prompt, options.isolator)
        log(f"isolate {d.id}: {prompt!r}")
        if d.id == engines.DRUMS:
            result.drums = audio
            continue
        result.audio[d.id] = audio
        if rms(audio) / (mix_rms + 1e-8) < MIN_STEM_RMS_RATIO:
            result.skipped.append(Skipped(d.id, "nearly silent"))

    # Each detected cut must sound like its instrument.
    pitched = [d.id for d in found if d.id != "drums"]
    for part in pitched:
        if hints or part in {s.id for s in result.skipped}:
            continue
        progress.step("verify", part)
        heard = instruments.sounds_like(result.audio[part], part, pitched)
        if heard != part:
            log(f"{part} cut sounds like {heard}: dropped")
            result.skipped.append(Skipped(part, f"sounds like {spec_for(heard).name}"))
    # Always the cut, even for one instrument: told it's (say) a violin,
    # MuScriptor would write the whole orchestra of the raw recording as
    # violin. A solo is transcribed with separation="none".
    skipped = {s.id for s in result.skipped}
    kept = [p for p in result.audio if p not in skipped]
    weight = RATE["transcribe"] * duration
    with_drums = [engines.DRUMS] if result.drums is not None else []
    progress.plan([Step("transcribe", p, weight) for p in [*kept, *with_drums]])
    spectra: dict = {}
    for part in kept:
        progress.step("transcribe", part)
        result.parts[part], leaked = _transcribe_cut(part, pitched, options, result.audio, spectra)
        log(f"transcribe {part}: {len(result.parts[part])} notes, {leaked} leaked dropped")
    _transcribe_drums(result, options, mix_rms, log)


def find_doubles(parts: dict[str, list[NoteEvent]]) -> dict[str, str]:
    """Parts that mostly repeat a bigger part's notes: {part: the part it
    repeats}. Exact pitches only: a bass an octave under the piano's left hand
    is a real part."""
    order = sorted(parts, key=lambda p: len(parts[p]), reverse=True)
    onsets = {
        p: _onsets_by_pitch(parts[p]) for p in order
    }
    doubles: dict[str, str] = {}
    for i, small in enumerate(order):
        notes = parts[small]
        if not notes:
            continue
        for big in order[:i]:
            if big in doubles:
                continue
            index = onsets[big]
            repeated = sum(
                _has_onset_near(index.get(n["midi_note"]), n["onset_time"]) for n in notes
            )
            if repeated / len(notes) >= DOUBLE_SHARE:
                doubles[small] = big
                break
    return doubles


def _onsets_by_pitch(notes: list[NoteEvent]) -> dict[int, np.ndarray]:
    by_pitch: dict[int, list[float]] = {}
    for n in notes:
        by_pitch.setdefault(n["midi_note"], []).append(n["onset_time"])
    return {p: np.sort(np.array(t)) for p, t in by_pitch.items()}


def _has_onset_near(onsets: np.ndarray | None, t: float) -> bool:
    if onsets is None:
        return False
    i = int(np.searchsorted(onsets, t))
    near = onsets[max(0, i - 1): i + 1]
    return bool(near.size and np.min(np.abs(near - t)) <= DOUBLE_ONSET_S)

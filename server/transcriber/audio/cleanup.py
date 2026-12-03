"""Clean-up after transcription (no AI: the audio's spectrum and note rules).

  re-strikes  MuScriptor often ends a note and starts the same pitch again at
              the same instant: a held note chopped in pieces, or a real
              repeated note. A real one has a new attack: the pitch gets
              louder right then. Without one, the pieces are merged. On saved
              jobs about half of these had no attack at all (and a held
              flute or timpani came out as up to 100 repeated notes).
  doubled     The same note at the same moment in two parts. Isolated cuts
              leak into each other, so the audio can't tell which part owns
              it (both cuts are about as loud); real unisons exist too. It's
              a sheet option instead (see doubled_notes, sheet.py): shown
              only in the bigger part by default.
  leaks       An isolated cut also holds some of the other instruments.
              Told every chosen instrument, MuScriptor labels a leaked note
              as its real instrument, but sometimes labels a real note as
              another one. The cuts' loudness at the pitch decides.
  quiet       Told only its own instrument, MuScriptor writes a cut's faint
              leaks (a guitar under an isolated violin) as that instrument's
              notes. They're far quieter in the cut than its real notes.
  strays      A few notes octaves away from everything else the part plays
              (3-4 octaves up): harmonics or noise, not the instrument.
"""

from collections.abc import Callable

import librosa
import numpy as np

from ..config import SR
from .engines import NoteEvent

RESTRIKE_GAP_S = 0.03  # a note restarting this soon after ending
ATTACK_RATIO = 1.25  # louder by this much right after: a real new attack
DOUBLED_ONSET_S = 0.05
LEAK_WINDOW_S = 0.3  # loudness compared over a note's first moments

_SR = 22050  # spectrum resolution is plenty at this rate
_HOP = 256
_FFT = 4096


class Spectrum:
    """A part's audio as a magnitude spectrogram, to measure how loud a
    pitch is around a moment."""

    def __init__(self, audio: np.ndarray):
        mono = librosa.resample(audio.mean(0), orig_sr=SR, target_sr=_SR)
        self.mag = np.abs(librosa.stft(mono, n_fft=_FFT, hop_length=_HOP))
        self.freqs = librosa.fft_frequencies(sr=_SR, n_fft=_FFT)

    def loudness(self, midi: int, t0: float, t1: float) -> float:
        """Peak energy of the pitch's first three harmonics (±40 cents)
        between t0 and t1 seconds."""
        f0 = float(librosa.midi_to_hz(midi))
        rows = np.zeros(len(self.freqs), bool)
        for h in (1, 2, 3):
            rows |= (self.freqs >= f0 * h * 2 ** (-0.4 / 12)) & (
                self.freqs <= f0 * h * 2 ** (0.4 / 12)
            )
        a = max(int(t0 * _SR / _HOP), 0)
        b = max(int(t1 * _SR / _HOP), a + 1)
        seg = self.mag[rows, a:b]
        return float(seg.sum(0).max()) if seg.size else 0.0

    def has_attack(self, midi: int, t: float) -> bool:
        before = self.loudness(midi, t - 0.12, t - 0.02)
        after = self.loudness(midi, t, t + 0.06)
        return after >= ATTACK_RATIO * (before + 1e-9)


def merge_restrikes(notes: list[NoteEvent], spectrum: Spectrum) -> tuple[list[NoteEvent], int]:
    """Joins a note and the same pitch restarting right after it when the
    audio has no new attack there. Returns the notes (by onset) and how many
    were merged away."""
    by_pitch: dict[int, list[NoteEvent]] = {}
    for n in sorted(notes, key=lambda n: n["onset_time"]):
        by_pitch.setdefault(n["midi_note"], []).append(dict(n))  # type: ignore[arg-type]
    out: list[NoteEvent] = []
    merged = 0
    for pitch, seq in by_pitch.items():
        current = seq[0]
        for n in seq[1:]:
            restarts = n["onset_time"] - current["offset_time"] < RESTRIKE_GAP_S
            if restarts and not spectrum.has_attack(pitch, n["onset_time"]):
                current["offset_time"] = max(current["offset_time"], n["offset_time"])
                merged += 1
            else:
                out.append(current)
                current = n
        out.append(current)
    return sorted(out, key=lambda n: (n["onset_time"], n["midi_note"])), merged


def own_notes(
    part: str,
    heard: dict[str, list[NoteEvent]],
    spectrum: Callable[[str], Spectrum | None],
) -> tuple[list[NoteEvent], int]:
    """The notes of `part`'s cut, from MuScriptor's notes by label (`heard`).
    A note labelled as another instrument leaked in from it, unless the cut
    is the louder one at its pitch: then MuScriptor mislabelled a real note,
    and it's kept. Returns the notes (by onset) and how many were dropped.
    `spectrum(id)` is an instrument's cut, or None without one."""
    own = list(heard.get(part, []))
    mine = spectrum(part)
    dropped = 0
    for other, notes in heard.items():
        if other == part:
            continue
        theirs = spectrum(other)
        for n in notes:
            t0, pitch = n["onset_time"], n["midi_note"]
            t1 = min(n["offset_time"], t0 + LEAK_WINDOW_S)
            if theirs is None or mine is None or (
                mine.loudness(pitch, t0, t1) >= theirs.loudness(pitch, t0, t1)
            ):
                own.append(n)
            else:
                dropped += 1
    return sorted(own, key=lambda n: (n["onset_time"], n["midi_note"])), dropped


def doubled_notes(parts: dict[str, list[NoteEvent]]) -> dict[str, set[int]]:
    """Notes another part also plays (same pitch, onsets within
    DOUBLED_ONSET_S): {part: indexes of its notes to leave out}, so each is
    kept only in the part with the most notes (the first one on a tie)."""
    order = sorted(parts, key=lambda p: -len(parts[p]))  # stable: score order on ties
    onsets: dict[str, dict[int, np.ndarray]] = {}
    for p in order:
        by_pitch: dict[int, list[float]] = {}
        for n in parts[p]:
            by_pitch.setdefault(n["midi_note"], []).append(n["onset_time"])
        onsets[p] = {k: np.sort(np.array(v)) for k, v in by_pitch.items()}

    def plays(p: str, n: NoteEvent) -> bool:
        times = onsets[p].get(n["midi_note"])
        if times is None:
            return False
        i = int(np.searchsorted(times, n["onset_time"]))
        near = times[max(0, i - 1): i + 1]
        return bool(near.size and np.min(np.abs(near - n["onset_time"])) <= DOUBLED_ONSET_S)

    out: dict[str, set[int]] = {}
    for rank, p in enumerate(order):
        bigger = order[:rank]
        drop = {i for i, n in enumerate(parts[p]) if any(plays(b, n) for b in bigger)}
        if drop:
            out[p] = drop
    return out


QUIET_WINDOW_S = 0.3  # a note's loudness: its first moments


def quiet_notes(notes: list[NoteEvent], spectrum: Spectrum, below_db: float) -> set[int]:
    """Indexes of the notes more than `below_db` dB quieter (at their own
    pitch, in the part's audio) than the part's loud notes (its 90th
    percentile): leaks, not the instrument."""
    if len(notes) < 3:
        return set()
    loud = np.array([
        spectrum.loudness(
            n["midi_note"],
            n["onset_time"],
            max(min(n["onset_time"] + QUIET_WINDOW_S, n["offset_time"]), n["onset_time"] + 0.05),
        )
        for n in notes
    ])
    ref = float(np.percentile(loud, 90))
    if ref <= 0:
        return set()
    floor = ref * 10 ** (-below_db / 20)
    return {i for i, x in enumerate(loud) if x < floor}


STRAY_MIN_NOTES = 8  # fewer: too little to tell where the part plays


def stray_notes(notes: list[NoteEvent], octaves: float) -> set[int]:
    """Indexes of the notes more than `octaves` above or below where the part
    mostly plays (its 10th-90th percentile pitches)."""
    if len(notes) < STRAY_MIN_NOTES:
        return set()
    pitches = np.array([n["midi_note"] for n in notes])
    low, high = np.percentile(pitches, [10, 90])
    margin = 12 * octaves
    return {i for i, p in enumerate(pitches) if p > high + margin or p < low - margin}

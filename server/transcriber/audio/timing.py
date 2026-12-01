"""Tempo, meter and downbeats: the grid the sheet is written on."""

from dataclasses import dataclass

import librosa
import numpy as np
import torch

from ..config import SR
from .models import DEVICE


@dataclass
class Timing:
    """The grid the sheet is written on.

    A note at `t` seconds in the recording lands at quarter-note position
    `(t + lead) * bpm / 60`; `lead` (0 <= lead < one bar) shifts the music so
    bar lines fall on the detected downbeats.
    """

    bpm: float
    beats_per_bar: int
    lead: float
    steady: bool = True

    @property
    def bar_seconds(self) -> float:
        return self.beats_per_bar * 60.0 / self.bpm

    def to_json(self) -> dict:
        return {
            "bpm": round(self.bpm, 2),
            "beatsPerBar": self.beats_per_bar,
            "lead": round(self.lead, 4),
            "steady": self.steady,
        }

    @classmethod
    def from_json(cls, d: dict) -> "Timing":
        return cls(d["bpm"], d["beatsPerBar"], d["lead"], d.get("steady", True))


def _dominant_bpm(beats: np.ndarray) -> tuple[float, float] | None:
    """Tempo from the most common beat interval, and the share of beats that
    agree with it.

    The beat tracker sometimes locks onto a different pulse for whole
    sections (e.g. 1.5x on syncopated EDM: 143 vs 214 BPM). A straight-line
    fit through all beats then averages both into a tempo that is wrong
    everywhere (176). Only the beats agreeing with the dominant interval are
    used instead."""
    ibi = np.diff(beats)
    ibi = ibi[(ibi > 0.2) & (ibi < 2.0)]
    if len(ibi) < 8:
        return None
    hist, edges = np.histogram(ibi, bins=np.arange(0.2, 2.0, 0.01))
    smooth = np.convolve(hist, [1, 2, 1], mode="same")  # bins straddle frames
    mode = edges[np.argmax(smooth)] + 0.005
    agree = ibi[np.abs(ibi - mode) / mode < 0.08]
    rough = 60.0 / float(np.mean(agree))
    # Beat times come in ~20 ms frames, so that average is only good to ~0.5%,
    # which drifts by a bar over a long song. Refine it: the tempo whose grid
    # (anchored on a beat) lines up best with all beats over the whole song.
    candidates = np.arange(rough * 0.98, rough * 1.02, 0.01)
    anchor = beats[0]
    scores = [
        np.mean(np.cos(2 * np.pi * (beats - anchor) * bpm / 60.0)) for bpm in candidates
    ]
    return float(candidates[int(np.argmax(scores))]), len(agree) / len(ibi)


def detect_timing(mix: np.ndarray) -> Timing:
    """Tempo, meter and first downbeat via beat-this (ships with MuScriptor);
    falls back to librosa's tempo estimate in plain 4/4."""
    from muscriptor.utils.beats import BeatDetectionError, detect_grid

    try:
        grid = detect_grid(torch.from_numpy(mix), SR, device=DEVICE)
        bpm, steady = grid.bpm, grid.steady
        if not steady and grid.beats is not None:
            dominant = _dominant_bpm(grid.beats)
            if dominant and dominant[1] >= 0.4:
                print(f"Tempo: fitted {bpm:.1f} BPM is unsteady; using dominant "
                      f"{dominant[0]:.1f} BPM ({dominant[1]:.0%} of beats agree)")
                bpm, steady = dominant[0], dominant[1] >= 0.75
        beats_per_bar = grid.beats_per_bar or 4
        bar = beats_per_bar * 60.0 / bpm
        lead = (bar - grid.first_downbeat % bar) % bar
        return Timing(bpm, beats_per_bar, lead, steady)
    except BeatDetectionError as e:
        print(f"Beat detection failed ({e}); falling back to librosa tempo")
        tempo, _ = librosa.beat.beat_track(y=mix.mean(0), sr=SR)
        return Timing(float(np.atleast_1d(tempo)[0]) or 120.0, 4, 0.0, False)

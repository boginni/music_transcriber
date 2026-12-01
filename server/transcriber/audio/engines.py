"""Transcription engines: audio -> note events.

  muscriptor  Kyutai/Mirelo MuScriptor (2026): multi-instrument, labels every
              note with its instrument. Weights are CC BY-NC 4.0.
  piano       ByteDance high-resolution piano transcription (2020): piano only,
              everything it hears becomes piano notes.
  yourmt3     YourMT3+ (2024): multi-instrument in 13 broad classes, light and
              fast; runs in its own process (see yourmt3.py).
"""

import os
from collections import defaultdict
from typing import TypedDict

import librosa
import numpy as np
import torch

from ..config import SR
from ..progress import progress
from .models import models


class NoteEvent(TypedDict):
    onset_time: float  # seconds into the recording
    offset_time: float
    midi_note: int  # sounding pitch


def piano_notes(audio: np.ndarray) -> list[NoteEvent]:
    """ByteDance piano model on stereo SR audio."""
    from piano_transcription_inference import sample_rate

    mono = librosa.resample(audio.mean(0), orig_sr=SR, target_sr=sample_rate)
    models.use("piano")
    events = models.piano().transcribe(mono, os.devnull)["est_note_events"]
    return [
        NoteEvent(
            onset_time=float(e["onset_time"]),
            offset_time=float(e["offset_time"]),
            midi_note=int(e["midi_note"]),
        )
        for e in events
    ]


def muscriptor_notes(
    audio: np.ndarray, fast: bool = False, instruments: list[str] | None = None
) -> dict[str, list[NoteEvent]]:
    """MuScriptor on stereo SR audio, grouped by its instrument labels
    (e.g. "acoustic_piano", "voice", "electric_bass"). Drums are left out:
    they have no pitches to write on a staff.

    By default chunks are generated one after another so each can be told
    which notes are still held from the previous one ("prelude forcing").
    `fast` generates 4 chunks at once instead: ~2.5x faster, slightly worse
    at the 5-second chunk boundaries.

    `instruments` (MuScriptor labels) restricts which instruments the model may
    write. It often hears a part correctly but labels it inconsistently (e.g.
    a synth as strings, then guitar, then bass); naming the song's actual
    instruments makes it put those notes on the right staff."""
    from muscriptor import NoteEndEvent

    by_instrument: dict[str, list[NoteEvent]] = defaultdict(list)
    options: dict = dict(batch_size=4, prelude_forcing=False) if fast else {}
    if instruments:
        options["instruments"] = instruments
    models.use("muscriptor")
    duration, heard = audio.shape[1] / SR, 0.0
    for ev in models.muscriptor().transcribe((torch.from_numpy(audio), SR), **options):
        if not isinstance(ev, NoteEndEvent):
            continue
        heard = max(heard, ev.start_event.start_time)  # batched chunks come out of order
        progress.update(heard / duration)
        start = ev.start_event
        if start.instrument == "drums":
            continue
        by_instrument[start.instrument].append(
            NoteEvent(
                onset_time=float(start.start_time),
                offset_time=float(max(ev.end_time, start.start_time + 0.03)),
                midi_note=int(start.pitch),
            )
        )
    return dict(by_instrument)


def yourmt3_notes(
    audio: np.ndarray, instruments: list[str] | None = None
) -> dict[str, list[NoteEvent]]:
    """YourMT3+ on stereo SR audio, grouped by instrument label. Its classes
    are broad: each becomes the label the user named in it (`instruments`),
    else a default ("strings" -> string_ensemble). Drums are left out."""
    from .yourmt3 import label

    models.use("yourmt3")
    by_instrument: dict[str, list[NoteEvent]] = defaultdict(list)
    for n in models.yourmt3().transcribe(audio, progress.update):
        if n["drum"]:
            continue
        by_instrument[label(n["program"], instruments)].append(
            NoteEvent(
                onset_time=float(n["onset"]),
                offset_time=float(max(n["offset"], n["onset"] + 0.03)),
                midi_note=int(n["pitch"]),
            )
        )
    return dict(by_instrument)

"""Transcription engines: audio -> note events.

  muscriptor  Kyutai/Mirelo MuScriptor (2026): multi-instrument, labels every
              note with its instrument. Weights are CC BY-NC 4.0.
  piano       ByteDance high-resolution piano transcription (2020): piano only,
              everything it hears becomes piano notes.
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

DRUMS = "drums"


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
    audio: np.ndarray,
    fast: bool = False,
    instruments: list[str] | None = None,
    size: str = "large",
    drums: bool = False,
) -> dict[str, list[NoteEvent]]:
    """MuScriptor on stereo SR audio, grouped by its instrument labels
    (e.g. "acoustic_piano", "voice", "electric_bass"). Drum hits (MT3: a
    General MIDI percussion key, starting and ending at once) are kept as
    "drums" only when `drums` is set.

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
    for ev in models.muscriptor(size).transcribe((torch.from_numpy(audio), SR), **options):
        if not isinstance(ev, NoteEndEvent):
            continue
        heard = max(heard, ev.start_event.start_time)  # batched chunks come out of order
        progress.update(heard / duration)
        start = ev.start_event
        if start.instrument == DRUMS and not drums:
            continue
        by_instrument[start.instrument].append(
            NoteEvent(
                onset_time=float(start.start_time),
                offset_time=float(max(ev.end_time, start.start_time + 0.03)),
                midi_note=int(start.pitch),
            )
        )
    return dict(by_instrument)


def drum_hits(audio: np.ndarray, fast: bool = False, size: str = "large") -> list[NoteEvent]:
    """MuScriptor told it hears only drums: its hits, keyed by GM percussion note."""
    return muscriptor_notes(audio, fast, [DRUMS], size=size, drums=True).get(DRUMS, [])

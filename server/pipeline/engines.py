"""Audio -> note events, plus the beat grid the score is written on.

Engines:
  muscriptor  Kyutai/Mirelo MuScriptor (2026): multi-instrument, labels every
              note with its instrument. Weights are CC BY-NC 4.0.
  piano       ByteDance high-resolution piano transcription (2020): piano only,
              everything it hears becomes piano notes.

Either can run on the raw recording or on Demucs-separated stems.

A note event is {"onset_time": s, "offset_time": s, "midi_note": int}.
"""

import os
import threading
import urllib.request
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path

import librosa
import numpy as np
import torch

ROOT = Path(__file__).resolve().parent.parent
DEVICE = "cuda" if torch.cuda.is_available() else "cpu"
SR = 44100  # working rate for the mix, stems and beat tracking

MUSCRIPTOR_MODEL = os.environ.get("MUSCRIPTOR_MODEL", "large")

PIANO_CHECKPOINT = ROOT / "models" / "note_F1=0.9677_pedal_F1=0.9186.pth"
PIANO_CHECKPOINT_URL = (
    "https://zenodo.org/record/4034264/files/"
    "CRNN_note_F1%3D0.9677_pedal_F1%3D0.9186.pth?download=1"
)

# One request at a time on the GPU: several models at once would run out of VRAM.
gpu_lock = threading.Lock()


# ------------------------------------------------------------ model loading


class _Models:
    """Loaded on first use and then kept in memory."""

    def __init__(self):
        self._lock = threading.Lock()
        self._piano = None
        self._separator = None
        self._muscriptor = None

    def piano(self):
        with self._lock:
            if self._piano is None:
                import piano_transcription_inference.inference as pti
                from piano_transcription_inference import PianoTranscription

                # The library hard-codes batch_size=1 (one 10 s chunk per GPU
                # call); batching 16 chunks is ~4x faster.
                forward = pti.forward
                pti.forward = lambda m, x, batch_size: forward(m, x, batch_size=16)
                _ensure_piano_checkpoint()
                print(f"Loading piano transcription model on {DEVICE}...")
                self._piano = PianoTranscription(
                    device=DEVICE, checkpoint_path=str(PIANO_CHECKPOINT)
                )
            return self._piano

    def separator(self):
        with self._lock:
            if self._separator is None:
                from demucs.pretrained import get_model

                print("Loading Demucs source separation model (htdemucs_6s)...")
                self._separator = get_model("htdemucs_6s").to(DEVICE).eval()
            return self._separator

    def muscriptor(self):
        with self._lock:
            if self._muscriptor is None:
                import muscriptor.transcription_model as tm
                from muscriptor import TranscriptionModel

                # The loader reads the fp32 weights straight onto the GPU next to
                # the model, briefly needing ~2x the VRAM. Read them on the CPU.
                load_file = tm.load_file
                tm.load_file = lambda path, device: load_file(path, device="cpu")
                print(f"Loading MuScriptor ({MUSCRIPTOR_MODEL}) on {DEVICE}...")
                self._muscriptor = TranscriptionModel.load_model(
                    MUSCRIPTOR_MODEL,
                    device=DEVICE,
                    dtype="bfloat16" if DEVICE == "cuda" else None,
                )
            return self._muscriptor


models = _Models()


def _ensure_piano_checkpoint() -> None:
    # The library would shell out to wget; download it ourselves instead.
    if PIANO_CHECKPOINT.exists() and PIANO_CHECKPOINT.stat().st_size > 1.6e8:
        return
    PIANO_CHECKPOINT.parent.mkdir(exist_ok=True)
    print(f"Downloading piano model checkpoint to {PIANO_CHECKPOINT} (~165 MB)...")
    tmp = PIANO_CHECKPOINT.with_suffix(".part")
    urllib.request.urlretrieve(PIANO_CHECKPOINT_URL, tmp)
    tmp.rename(PIANO_CHECKPOINT)


# -------------------------------------------------------------------- audio


def load_mix(path: Path) -> np.ndarray:
    """The recording as stereo float32, shape (2, samples) @ 44.1 kHz."""
    wav, _ = librosa.load(str(path), sr=SR, mono=False)
    if wav.ndim == 1:
        wav = np.stack([wav, wav])
    return np.ascontiguousarray(wav[:2], dtype=np.float32)


def rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(np.square(x))))


def separate(mix: np.ndarray) -> dict[str, np.ndarray]:
    """Demucs stems (drums, bass, other, vocals, guitar, piano) like `mix`."""
    from demucs.apply import apply_model

    sep = models.separator()
    t = torch.from_numpy(mix)
    ref = t.mean(0)  # same normalization as the demucs CLI
    mean, std = ref.mean(), ref.std() + 1e-8
    with torch.no_grad():
        out = apply_model(sep, ((t - mean) / std)[None], device=DEVICE, split=True, overlap=0.25)[0]
    out = (out * std + mean).cpu().numpy()
    return {name: out[i] for i, name in enumerate(sep.sources)}


# ------------------------------------------------------------------ engines


def piano_notes(audio: np.ndarray) -> list[dict]:
    """ByteDance piano model on stereo 44.1k audio."""
    from piano_transcription_inference import sample_rate

    mono = librosa.resample(audio.mean(0), orig_sr=SR, target_sr=sample_rate)
    events = models.piano().transcribe(mono, os.devnull)["est_note_events"]
    return [
        {
            "onset_time": float(e["onset_time"]),
            "offset_time": float(e["offset_time"]),
            "midi_note": int(e["midi_note"]),
        }
        for e in events
    ]


def muscriptor_notes(
    audio: np.ndarray, fast: bool = False, instruments: list[str] | None = None
) -> dict[str, list[dict]]:
    """MuScriptor on stereo 44.1k audio, grouped by its instrument labels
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

    by_instrument: dict[str, list[dict]] = defaultdict(list)
    options: dict = dict(batch_size=4, prelude_forcing=False) if fast else {}
    if instruments:
        options["instruments"] = instruments
    for ev in models.muscriptor().transcribe((torch.from_numpy(audio), SR), **options):
        if not isinstance(ev, NoteEndEvent):
            continue
        start = ev.start_event
        if start.instrument == "drums":
            continue
        by_instrument[start.instrument].append(
            {
                "onset_time": float(start.start_time),
                "offset_time": float(max(ev.end_time, start.start_time + 0.03)),
                "midi_note": int(start.pitch),
            }
        )
    return dict(by_instrument)


# --------------------------------------------------------------- beat grid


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

"""Proof-of-concept local transcription server.

MP3 -> (Demucs htdemucs_6s, GPU) isolated stem, e.g. piano
    -> (ByteDance piano transcription model, GPU) -> note events
     -> (music21) quantized two-staff piano score -> MusicXML
     -> (verovio + cairosvg) PNG pages

Run:  uv run uvicorn server:app --port 8765
"""

import shutil
from typing import Literal
import urllib.request
import uuid
from pathlib import Path

import cairosvg
import librosa
import numpy as np
import soundfile as sf
import torch
import verovio
from demucs.apply import apply_model
from demucs.pretrained import get_model
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.staticfiles import StaticFiles
from music21 import analysis, chord, clef, instrument, key, layout, metadata, meter, note, pitch, stream
from piano_transcription_inference import PianoTranscription, sample_rate

ROOT = Path(__file__).parent
OUTPUT = ROOT / "output"
OUTPUT.mkdir(exist_ok=True)

CHECKPOINT = ROOT / "models" / "note_F1=0.9677_pedal_F1=0.9186.pth"
CHECKPOINT_URL = (
    "https://zenodo.org/record/4034264/files/"
    "CRNN_note_F1%3D0.9677_pedal_F1%3D0.9186.pth?download=1"
)

GRID = 4  # quantize to 16th notes (4 per quarter)
SPLIT_PITCH = 60  # middle C: >= goes to treble staff

# "Simplify" mode: aim for something a human can sight-read/play.
MIN_NOTE_SEC = 0.06  # shorter detections are mostly artifacts
MAX_RH_NOTES = 3  # right hand keeps the top (melody) note + 2 below
MAX_LH_NOTES = 2  # left hand keeps the bass note + 1 above


def _ensure_checkpoint() -> None:
    # The library would shell out to wget; download it ourselves instead.
    if CHECKPOINT.exists() and CHECKPOINT.stat().st_size > 1.6e8:
        return
    CHECKPOINT.parent.mkdir(exist_ok=True)
    print(f"Downloading model checkpoint to {CHECKPOINT} (~165 MB)...")
    tmp = CHECKPOINT.with_suffix(".part")
    urllib.request.urlretrieve(CHECKPOINT_URL, tmp)
    tmp.rename(CHECKPOINT)


_ensure_checkpoint()
DEVICE = "cuda" if torch.cuda.is_available() else "cpu"
print(f"Loading piano transcription model on {DEVICE}...")
transcriptor = PianoTranscription(device=DEVICE, checkpoint_path=str(CHECKPOINT))

print("Loading Demucs source separation model (htdemucs_6s)...")
separator = get_model("htdemucs_6s").to(DEVICE).eval()
# separator.sources == ['drums', 'bass', 'other', 'vocals', 'guitar', 'piano']

# What the user can ask to transcribe. "no_drums" sums every stem except drums.
Stem = Literal["piano", "vocals", "guitar", "bass", "other", "no_drums", "full"]

app = FastAPI()
app.mount("/files", StaticFiles(directory=OUTPUT), name="files")


def _q(seconds: float, beats_per_sec: float) -> float:
    """Seconds -> quarterLength snapped to the grid."""
    return round(seconds * beats_per_sec * GRID) / GRID


def _spell(midi: int, flats: bool) -> pitch.Pitch:
    p = pitch.Pitch(midi=midi)
    if flats and p.accidental is not None and p.accidental.name == "sharp":
        p = p.getEnharmonic()
    return p


def _build_part(
    events, beats_per_sec: float, treble: bool, simplify: bool, flats: bool
) -> stream.Part:
    part = stream.Part()
    part.insert(0, instrument.Piano())
    part.insert(0, clef.TrebleClef() if treble else clef.BassClef())

    # Group notes that start on the same grid position into chords.
    groups: dict[float, list] = {}
    for ev in events:
        start = _q(ev["onset_time"], beats_per_sec)
        dur = max(1 / GRID, _q(ev["offset_time"], beats_per_sec) - start)
        groups.setdefault(start, []).append((ev["midi_note"], dur))

    for start, items in sorted(groups.items()):
        dur = max(d for _, d in items)
        pitches = sorted({p for p, _ in items})
        if simplify:
            # Right hand: keep the highest notes. Left hand: keep the lowest.
            pitches = pitches[-MAX_RH_NOTES:] if treble else pitches[:MAX_LH_NOTES]
        spelled = [_spell(p, flats) for p in pitches]
        el = note.Note(spelled[0]) if len(spelled) == 1 else chord.Chord(spelled)
        el.quarterLength = dur
        part.insert(start, el)

    # chordify resolves overlapping notes into a single readable voice.
    flat = part.chordify()
    flat.insert(0, clef.TrebleClef() if treble else clef.BassClef())
    return flat


def _detect_key(note_events) -> key.Key:
    """Krumhansl key-finding over all detected pitches, weighted by duration."""
    s = stream.Stream()
    for ev in note_events:
        n = note.Note(ev["midi_note"])
        dur = float(ev["offset_time"] - ev["onset_time"])
        n.quarterLength = max(0.25, round(dur * 4) / 4)
        s.append(n)
    return analysis.discrete.KrumhanslSchmuckler().getSolution(s)


def _build_score(
    note_events, bpm: float, title: str, simplify: bool
) -> tuple[stream.Score, key.Key]:
    bps = bpm / 60.0
    if simplify:
        note_events = [
            e for e in note_events if e["offset_time"] - e["onset_time"] >= MIN_NOTE_SEC
        ]
    k = _detect_key(note_events)
    flats = k.sharps < 0
    right = [e for e in note_events if e["midi_note"] >= SPLIT_PITCH]
    left = [e for e in note_events if e["midi_note"] < SPLIT_PITCH]

    score = stream.Score()
    score.metadata = metadata.Metadata(title=title, composer="")
    rh = _build_part(right, bps, treble=True, simplify=simplify, flats=flats)
    lh = _build_part(left, bps, treble=False, simplify=simplify, flats=flats)
    for part in (rh, lh):
        part.insert(0, key.KeySignature(k.sharps))
        part.insert(0, meter.TimeSignature("4/4"))
    score.insert(0, rh)
    score.insert(0, lh)
    score.insert(0, layout.StaffGroup([rh, lh], symbol="brace"))
    return score, k


def _render_pages(musicxml_path: Path, out_dir: Path) -> list[str]:
    # Requests run in a worker thread, where verovio can't locate its bundled
    # fonts on its own, so point it at them explicitly.
    tk = verovio.toolkit(False)
    tk.setResourcePath(str(Path(verovio.__file__).parent / "data"))
    tk.setOptions(
        {
            "pageWidth": 2100,
            "pageHeight": 2970,
            "scale": 45,
            "adjustPageHeight": False,
            "breaks": "auto",
        }
    )
    if not tk.loadFile(str(musicxml_path)):
        raise RuntimeError("verovio could not load the MusicXML")
    names = []
    for page in range(1, tk.getPageCount() + 1):
        svg = tk.renderToSVG(page)
        name = f"page_{page}.png"
        cairosvg.svg2png(
            bytestring=svg.encode(),
            write_to=str(out_dir / name),
            background_color="white",
            output_width=1240,
        )
        names.append(name)
    return names


def _separate(audio_path: Path, stem: str) -> np.ndarray:
    """Returns the requested stem as stereo float32, shape (2, samples) @ 44.1k."""
    wav, _ = librosa.load(str(audio_path), sr=separator.samplerate, mono=False)
    if wav.ndim == 1:
        wav = np.stack([wav, wav])
    mix = torch.from_numpy(wav[:2]).float()
    # Same normalization the demucs CLI does.
    ref = mix.mean(0)
    mean, std = ref.mean(), ref.std() + 1e-8
    with torch.no_grad():
        sources = apply_model(
            separator, ((mix - mean) / std)[None], device=DEVICE, split=True, overlap=0.25
        )[0]
    sources = sources * std + mean  # (n_sources, 2, samples)

    names = separator.sources
    if stem == "no_drums":
        picked = sum(sources[i] for i, n in enumerate(names) if n != "drums")
    else:
        picked = sources[names.index(stem)]
    return picked.cpu().numpy()


@app.get("/health")
def health():
    return {"ok": True, "device": DEVICE}


@app.post("/transcribe")
def transcribe(
    file: UploadFile = File(...),
    stem: Stem = Form("piano"),
    simplify: bool = Form(True),
):
    job_id = uuid.uuid4().hex[:12]
    job_dir = OUTPUT / job_id
    job_dir.mkdir()
    suffix = Path(file.filename or "audio.mp3").suffix or ".mp3"
    audio_path = job_dir / f"input{suffix}"
    with audio_path.open("wb") as f:
        shutil.copyfileobj(file.file, f)

    try:
        full_mix, _ = librosa.load(str(audio_path), sr=sample_rate, mono=True)
    except Exception as e:  # noqa: BLE001
        raise HTTPException(400, f"Could not decode audio: {e}") from e

    # Tempo from the full mix: drums make beat tracking much more reliable.
    tempo_est, _ = librosa.beat.beat_track(y=full_mix, sr=sample_rate)
    bpm = float(np.atleast_1d(tempo_est)[0]) or 120.0

    stem_url = None
    if stem == "full":
        audio = full_mix
    else:
        isolated = _separate(audio_path, stem)
        # Saved so the user can hear what the transcriber actually got.
        sf.write(job_dir / "stem.wav", isolated.T, separator.samplerate)
        stem_url = f"/files/{job_id}/stem.wav"
        audio = librosa.resample(
            isolated.mean(0), orig_sr=separator.samplerate, target_sr=sample_rate
        )

    midi_path = job_dir / "transcription.mid"
    result = transcriptor.transcribe(audio, str(midi_path))
    events = result["est_note_events"]
    if len(events) == 0:
        raise HTTPException(422, f"No notes detected in the '{stem}' stem")

    score, detected_key = _build_score(events, bpm, Path(file.filename or "Untitled").stem, simplify)
    xml_path = job_dir / "score.musicxml"
    score.write("musicxml", fp=str(xml_path))

    pages = _render_pages(xml_path, job_dir)
    base = f"/files/{job_id}"
    return {
        "id": job_id,
        "bpm": round(bpm, 1),
        "stem": stem,
        "key": f"{detected_key.tonic.name} {detected_key.mode}",
        "stemAudio": stem_url,
        "noteCount": len(events),
        "pages": [f"{base}/{p}" for p in pages],
        "midi": f"{base}/transcription.mid",
        "musicxml": f"{base}/score.musicxml",
    }

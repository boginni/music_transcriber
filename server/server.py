"""Proof-of-concept local transcription server.

MP3 -> (ByteDance piano transcription model, GPU) -> note events
     -> (music21) quantized two-staff piano score -> MusicXML
     -> (verovio + cairosvg) PNG pages

Run:  uv run uvicorn server:app --port 8765
"""

import shutil
import urllib.request
import uuid
from pathlib import Path

import cairosvg
import librosa
import numpy as np
import torch
import verovio
from fastapi import FastAPI, File, HTTPException, UploadFile
from fastapi.staticfiles import StaticFiles
from music21 import chord, clef, instrument, layout, metadata, meter, note, stream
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

app = FastAPI()
app.mount("/files", StaticFiles(directory=OUTPUT), name="files")


def _q(seconds: float, beats_per_sec: float) -> float:
    """Seconds -> quarterLength snapped to the grid."""
    return round(seconds * beats_per_sec * GRID) / GRID


def _build_part(events, beats_per_sec: float, treble: bool) -> stream.Part:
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
        el = note.Note(pitches[0]) if len(pitches) == 1 else chord.Chord(pitches)
        el.quarterLength = dur
        part.insert(start, el)

    # chordify resolves overlapping notes into a single readable voice.
    flat = part.chordify()
    flat.insert(0, clef.TrebleClef() if treble else clef.BassClef())
    return flat


def _build_score(note_events, bpm: float, title: str) -> stream.Score:
    bps = bpm / 60.0
    right = [e for e in note_events if e["midi_note"] >= SPLIT_PITCH]
    left = [e for e in note_events if e["midi_note"] < SPLIT_PITCH]

    score = stream.Score()
    score.metadata = metadata.Metadata(title=title, composer="")
    rh = _build_part(right, bps, treble=True)
    lh = _build_part(left, bps, treble=False)
    rh.insert(0, meter.TimeSignature("4/4"))
    lh.insert(0, meter.TimeSignature("4/4"))
    score.insert(0, rh)
    score.insert(0, lh)
    score.insert(0, layout.StaffGroup([rh, lh], symbol="brace"))
    return score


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


@app.get("/health")
def health():
    return {"ok": True, "device": DEVICE}


@app.post("/transcribe")
def transcribe(file: UploadFile = File(...)):
    job_id = uuid.uuid4().hex[:12]
    job_dir = OUTPUT / job_id
    job_dir.mkdir()
    suffix = Path(file.filename or "audio.mp3").suffix or ".mp3"
    audio_path = job_dir / f"input{suffix}"
    with audio_path.open("wb") as f:
        shutil.copyfileobj(file.file, f)

    try:
        audio, _ = librosa.load(str(audio_path), sr=sample_rate, mono=True)
    except Exception as e:  # noqa: BLE001
        raise HTTPException(400, f"Could not decode audio: {e}") from e

    tempo_est, _ = librosa.beat.beat_track(y=audio, sr=sample_rate)
    bpm = float(np.atleast_1d(tempo_est)[0]) or 120.0

    midi_path = job_dir / "transcription.mid"
    result = transcriptor.transcribe(audio, str(midi_path))
    events = result["est_note_events"]
    if len(events) == 0:
        raise HTTPException(422, "No notes detected")

    score = _build_score(events, bpm, Path(file.filename or "Untitled").stem)
    xml_path = job_dir / "score.musicxml"
    score.write("musicxml", fp=str(xml_path))

    pages = _render_pages(xml_path, job_dir)
    base = f"/files/{job_id}"
    return {
        "id": job_id,
        "bpm": round(bpm, 1),
        "noteCount": len(events),
        "pages": [f"{base}/{p}" for p in pages],
        "midi": f"{base}/transcription.mid",
        "musicxml": f"{base}/score.musicxml",
    }

"""Proof-of-concept local transcription server.

POST   /transcribe            audio -> notes (expensive: AI models on the
                              GPU), saved as job state, then a first sheet
POST   /jobs/{id}/transcribe  same, reusing a saved job's recording
POST   /jobs/{id}/score       rebuild the sheet from saved notes with another
                              choice of parts / simplify (cheap, no AI)
POST   /jobs/{id}/instrument  re-synthesize one part with another instrument
GET    /jobs                  the library: every saved transcription
GET    /jobs/{id}             reopen one (its last sheet, instantly)
DELETE /jobs/{id}             delete one and its files

Everything lives in output/<job id>/: job.json (notes + settings) and
sheet.json (the last sheet response) make a job reopenable.

Pipeline (see pipeline/):
  engines   recording [-> Demucs stems] -> MuScriptor or piano model -> notes;
            beat-this -> tempo, meter, downbeats
  score     notes -> one staff per part (music21) -> MusicXML
  render    MusicXML -> PNG pages + note positions/timing (verovio)
  playback  staves -> MIDI -> audio per part (FluidSynth)

Run:  uv run uvicorn server:app --port 8765
"""

import json
import re
import shutil
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Literal

import soundfile as sf
import torch
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.staticfiles import StaticFiles

from pipeline import engines, playback, render
from pipeline.engines import SR, Timing
from pipeline.score import (
    INSTRUMENT_SPECS,
    MIN_PART_NOTES,
    build_score,
    score_order,
    spec_for,
)

ROOT = Path(__file__).parent
OUTPUT = ROOT / "output"
OUTPUT.mkdir(exist_ok=True)

MIN_STEM_RMS_RATIO = 0.06  # separated stems quieter than this vs. the mix are bleed

# Bump when tempo/downbeat detection improves: older saved jobs get their
# beat grid re-detected (and their sheet rebuilt) the next time they're opened.
TIMING_VERSION = 2

app = FastAPI()
app.mount("/files", StaticFiles(directory=OUTPUT), name="files")


class _Timer:
    """Logs how long each pipeline step takes."""

    def __init__(self):
        self.t = time.perf_counter()

    def lap(self, label: str):
        now = time.perf_counter()
        print(f"  [{now - self.t:6.1f}s] {label}", flush=True)
        self.t = now


def _write_wav(path: Path, audio) -> None:
    sf.write(path, audio.T, SR, subtype="PCM_16")


# ------------------------------------------------------------------ job state


def _job_dir(job_id: str) -> Path:
    job_dir = OUTPUT / job_id
    if not re.fullmatch(r"[0-9a-f]{12}", job_id) or not (job_dir / "job.json").exists():
        raise HTTPException(404, "Unknown job")
    return job_dir


def _load_job(job_dir: Path) -> dict:
    return json.loads((job_dir / "job.json").read_text())


def _save_job(job_dir: Path, job: dict) -> None:
    (job_dir / "job.json").write_text(json.dumps(job))


def _url(job_dir: Path, name: str, version: int | None = None) -> str:
    # The version query busts client caches when a file is regenerated.
    return f"/files/{job_dir.name}/{name}" + (f"?v={version}" if version else "")


def _refresh_timing(job_dir: Path, job: dict) -> bool:
    """Re-detects an old job's beat grid with the current detector."""
    if job.get("timing_version") == TIMING_VERSION or not (job_dir / "mix.wav").exists():
        return False
    mix, _ = sf.read(job_dir / "mix.wav", dtype="float32")
    with engines.gpu_lock:
        timing = engines.detect_timing(mix.T.copy())
    print(f"Re-detected beat grid for {job_dir.name}: {job['timing']} -> {timing.to_json()}")
    job["timing"] = timing.to_json()
    job["timing_version"] = TIMING_VERSION
    return True


def _make_sheet(job_dir: Path, job: dict) -> dict:
    """Builds score, pages and playback for the job's current selection and
    returns the full response for the app."""
    timer = _Timer()
    job["version"] = job.get("version", 0) + 1
    v = job["version"]
    timing = Timing.from_json(job["timing"])
    selected = [p for p in job["selection"] if p in job["parts"]]
    if not selected:
        raise HTTPException(400, "Select at least one part")

    score, detected_key, staves = build_score(
        {p: job["parts"][p] for p in selected}, timing, job["title"], job["simplify"]
    )
    timer.lap("build score")
    xml_path = job_dir / "score.musicxml"
    score.write("musicxml", fp=str(xml_path))
    playback.write_midi([s for p in staves for s in staves[p]], timing, 0, job_dir / "score.mid")

    def synth(part: str):
        down = -12 if spec_for(part).written_octave_up else 0
        playback.write_midi(staves[part], timing, down, job_dir / f"play_{part}.mid")
        playback.render_synth(job_dir, part, job["programs"][part], timing)

    with ThreadPoolExecutor() as pool:
        list(pool.map(synth, staves))
    timer.lap("synthesize playback")

    pages, follow = render.render_pages(xml_path, job_dir, timing)
    timer.lap(f"render {len(pages)} pages")
    _save_job(job_dir, job)

    sheet = {
        "id": job_dir.name,
        "title": job["title"],
        "engine": job["engine"],
        "separated": job["separated"],
        "simplify": job["simplify"],
        "timing": job["timing"],
        "key": f"{detected_key.tonic.name} {detected_key.mode}",
        "parts": [
            {
                "id": p,
                "name": spec_for(p).name,
                "notes": len(job["parts"][p]),
                "included": p in staves,
                "original": job["originals"].get(p),
                "synth": _url(job_dir, f"synth_{p}.wav", v) if p in staves else None,
                "program": job["programs"][p],
            }
            for p in score_order(job["parts"])
        ],
        "skipped": job["skipped"],
        "mix": job["mix"],
        "drums": job["drums"],
        "pages": [_url(job_dir, p, v) for p in pages],
        "midi": _url(job_dir, "score.mid", v),
        "musicxml": _url(job_dir, "score.musicxml", v),
        "follow": follow,
        "programs": playback.GM_CHOICES,
    }
    (job_dir / "sheet.json").write_text(json.dumps(sheet))
    return sheet


# ------------------------------------------------------------------------ API


@app.get("/health")
def health():
    return {"ok": True, "device": engines.DEVICE, "muscriptor": engines.MUSCRIPTOR_MODEL}


Engine = Literal["muscriptor", "piano"]


def _hints(instruments: str) -> list[str]:
    """Comma-separated MuScriptor labels -> validated list (empty = auto)."""
    names = [n.strip() for n in instruments.split(",") if n.strip()]
    unknown = [n for n in names if n not in INSTRUMENT_SPECS]
    if unknown:
        raise HTTPException(400, f"Unknown instruments: {', '.join(unknown)}")
    return names


@app.get("/instruments")
def list_instruments():
    """Instruments MuScriptor can be told to look for (hints)."""
    return [{"id": k, "name": spec.name} for k, spec in INSTRUMENT_SPECS.items()]


@app.post("/transcribe")
def transcribe(
    file: UploadFile = File(...),
    engine: Engine = Form("muscriptor"),
    # False: the engine hears the raw recording. True: Demucs splits it into
    # stems first and each stem is transcribed on its own.
    separate: bool = Form(False),
    simplify: bool = Form(True),
    # MuScriptor only: batch chunks, ~2.5x faster, slightly worse at chunk edges.
    fast: bool = Form(False),
    # MuScriptor raw only: comma-separated labels the song contains, e.g.
    # "voice,synth_lead,electric_bass". Empty: detect any instrument.
    instruments: str = Form(""),
):
    hints = _hints(instruments)
    job_dir = OUTPUT / uuid.uuid4().hex[:12]
    job_dir.mkdir()
    suffix = Path(file.filename or "audio.mp3").suffix or ".mp3"
    with (job_dir / f"input{suffix}").open("wb") as f:
        shutil.copyfileobj(file.file, f)
    title = Path(file.filename or "Untitled").stem
    return _run_job(job_dir, title, engine, separate, simplify, fast, hints)


@app.post("/jobs/{job_id}/transcribe")
def transcribe_again(
    job_id: str,
    engine: Engine = Form("muscriptor"),
    separate: bool = Form(False),
    simplify: bool = Form(True),
    fast: bool = Form(False),
    instruments: str = Form(""),
):
    """A new job from a saved job's recording, e.g. to try another engine."""
    hints = _hints(instruments)
    src = _job_dir(job_id)
    inputs = list(src.glob("input.*"))
    if not inputs:
        raise HTTPException(404, "This job's recording is gone")
    job_dir = OUTPUT / uuid.uuid4().hex[:12]
    job_dir.mkdir()
    shutil.copy(inputs[0], job_dir / inputs[0].name)
    return _run_job(job_dir, _load_job(src)["title"], engine, separate, simplify, fast, hints)


def _run_job(
    job_dir: Path, title: str, engine: str, separate: bool, simplify: bool, fast: bool,
    hints: list[str],
):
    try:
        return _transcribe_job(job_dir, title, engine, separate, simplify, fast, hints)
    except BaseException:
        shutil.rmtree(job_dir, ignore_errors=True)  # don't leave half a job in the library
        raise


def _transcribe_job(
    job_dir: Path, title: str, engine: str, separate: bool, simplify: bool, fast: bool,
    hints: list[str],
) -> dict:
    audio_path = next(job_dir.glob("input.*"))
    timer = _Timer()
    try:
        mix = engines.load_mix(audio_path)
    except Exception as e:  # noqa: BLE001
        raise HTTPException(400, f"Could not decode audio: {e}") from e
    _write_wav(job_dir / "mix.wav", mix)
    timer.lap("decode")

    parts: dict[str, list[dict]] = {}
    originals: dict[str, str] = {}
    skipped: list[dict] = []
    drums_url = None

    with engines.gpu_lock:
        timing = engines.detect_timing(mix)
        timer.lap(f"beats: {timing.bpm:.1f} BPM, {timing.beats_per_bar}/4")

        if separate:
            stems = engines.separate(mix)
            _write_wav(job_dir / "drums.wav", stems["drums"])
            drums_url = _url(job_dir, "drums.wav")
            timer.lap("demucs separation")
            mix_rms = engines.rms(mix)
            for stem in ("vocals", "other", "guitar", "piano", "bass"):
                audio = stems[stem]
                _write_wav(job_dir / f"{stem}.wav", audio)
                originals[stem] = _url(job_dir, f"{stem}.wav")
                if engines.rms(audio) / (mix_rms + 1e-8) < MIN_STEM_RMS_RATIO:
                    skipped.append({"id": stem, "name": spec_for(stem).name,
                                    "reason": "nearly silent", "original": originals[stem]})
                    continue
                if engine == "piano":
                    parts[stem] = engines.piano_notes(audio)
                else:
                    # Whatever MuScriptor finds in a stem belongs to that stem.
                    found = engines.muscriptor_notes(audio, fast)
                    parts[stem] = [e for evs in found.values() for e in evs]
                timer.lap(f"transcribe {stem}")
        elif engine == "piano":
            parts["piano"] = engines.piano_notes(mix)
            timer.lap("transcribe (piano model, raw)")
        else:
            parts = engines.muscriptor_notes(mix, fast, hints or None)
            timer.lap(f"transcribe (MuScriptor, raw): {sorted(parts)}")
        if torch.cuda.is_available():
            torch.cuda.empty_cache()

    for p in list(parts):
        if len(parts[p]) < MIN_PART_NOTES:
            skipped.append({"id": p, "name": spec_for(p).name,
                            "reason": "too few notes", "original": originals.get(p)})
            del parts[p]
    if not parts:
        raise HTTPException(422, "No notes found in this recording")

    job = {
        "title": title,
        "created": time.time(),
        "duration": round(mix.shape[1] / SR, 1),
        "fast": fast,
        "hints": hints if engine == "muscriptor" and not separate else [],
        "engine": engine,
        "separated": separate,
        "timing": timing.to_json(),
        "timing_version": TIMING_VERSION,
        "parts": parts,
        "originals": originals,
        "skipped": skipped,
        "mix": _url(job_dir, "mix.wav"),
        "drums": drums_url,
        "programs": {p: spec_for(p).program for p in parts},
        "selection": list(parts),
        "simplify": simplify,
    }
    return _make_sheet(job_dir, job)


@app.post("/jobs/{job_id}/score")
def rescore(
    job_id: str,
    # Comma-separated part ids, e.g. "voice" for a melody-only sheet.
    parts: str = Form(...),
    simplify: bool = Form(True),
):
    job_dir = _job_dir(job_id)
    job = _load_job(job_dir)
    _refresh_timing(job_dir, job)
    job["selection"] = [p.strip() for p in parts.split(",") if p.strip() in job["parts"]]
    job["simplify"] = simplify
    return _make_sheet(job_dir, job)


@app.post("/jobs/{job_id}/instrument")
def change_instrument(job_id: str, part: str = Form(...), program: int = Form(...)):
    """Re-synthesize one part with a different General MIDI instrument."""
    job_dir = _job_dir(job_id)
    job = _load_job(job_dir)
    if part not in job["parts"] or not (job_dir / f"play_{part}.mid").exists():
        raise HTTPException(404, "Unknown part")
    if not 0 <= program <= 127:
        raise HTTPException(400, "program must be 0-127")
    playback.render_synth(job_dir, part, program, Timing.from_json(job["timing"]))
    job["programs"][part] = program
    job["version"] = job.get("version", 0) + 1
    _save_job(job_dir, job)
    synth = _url(job_dir, f"synth_{part}.wav", job["version"])

    sheet_path = job_dir / "sheet.json"
    if sheet_path.exists():  # so reopening the job keeps the new instrument
        sheet = json.loads(sheet_path.read_text())
        for p in sheet["parts"]:
            if p["id"] == part:
                p["program"], p["synth"] = program, synth
        sheet_path.write_text(json.dumps(sheet))
    return {"synth": synth}


# -------------------------------------------------------------------- library


@app.get("/jobs")
def list_jobs():
    """Saved transcriptions, newest first (without their notes)."""
    jobs = []
    for job_dir in OUTPUT.iterdir():
        if not (job_dir / "job.json").exists():
            continue  # unfinished, or from before jobs were saved
        job = _load_job(job_dir)
        jobs.append(
            {
                "id": job_dir.name,
                "title": job["title"],
                "created": job.get("created", (job_dir / "job.json").stat().st_mtime),
                "duration": job.get("duration"),
                "engine": job["engine"],
                "separated": job["separated"],
                "fast": job.get("fast", False),
                "hints": [spec_for(h).name for h in job.get("hints", [])],
                "parts": [spec_for(p).name for p in score_order(job["parts"])],
            }
        )
    return sorted(jobs, key=lambda j: j["created"], reverse=True)


@app.get("/jobs/{job_id}")
def open_job(job_id: str):
    job_dir = _job_dir(job_id)
    job = _load_job(job_dir)
    sheet_path = job_dir / "sheet.json"
    # Saved before sheets were kept, or with an outdated beat grid: rebuild.
    if _refresh_timing(job_dir, job) or not sheet_path.exists():
        return _make_sheet(job_dir, job)
    return json.loads(sheet_path.read_text())


@app.delete("/jobs/{job_id}")
def delete_job(job_id: str):
    shutil.rmtree(_job_dir(job_id))
    return {"deleted": job_id}

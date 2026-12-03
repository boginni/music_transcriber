"""Fixtures: a job store in a temp folder and a fake AI pipeline, so the suite
runs in seconds without a GPU or model downloads."""

import io
import json
import math
import struct
import wave

import numpy as np
import pytest
from fastapi.testclient import TestClient

from transcriber.api import app, service
from transcriber.audio.instruments import Analysis, Detection
from transcriber.audio.pipeline import Options, Skipped, Transcription
from transcriber.audio.timing import Timing
from transcriber.jobs import JobStore
from transcriber.service import TranscriberService

TIMING = Timing(bpm=120.0, beats_per_bar=4, lead=0.0)


def scale(start_s: float = 0.0, low: int = 48, count: int = 16) -> list[dict]:
    """Quarter notes (0.5 s at 120 BPM) up the C major scale."""
    steps = [0, 2, 4, 5, 7, 9, 11]
    return [
        {
            "onset_time": start_s + i * 0.5,
            "offset_time": start_s + i * 0.5 + 0.45,
            "midi_note": low + 12 * (i // 7) + steps[i % 7],
        }
        for i in range(count)
    ]


def wav_bytes(seconds: float = 2.0, sr: int = 22050) -> bytes:
    """A short sine tone as a WAV file (an upload)."""
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(
            b"".join(
                struct.pack("<h", int(8000 * math.sin(2 * math.pi * 440 * i / sr)))
                for i in range(int(seconds * sr))
            )
        )
    return buf.getvalue()


class FakePipeline:
    """Stands in for audio.pipeline.transcribe; records what it was asked."""

    def __init__(self):
        self.calls: list[Options] = []
        self.mixes: list[np.ndarray] = []

    def __call__(self, mix: np.ndarray, options: Options, log=print) -> Transcription:
        self.calls.append(options)
        self.mixes.append(mix)
        silence = np.zeros((2, mix.shape[1]), dtype=np.float32)
        if options.separation == "instruments":
            return Transcription(
                TIMING,
                parts={"acoustic_piano": scale(), "electric_bass": scale(low=28)},
                audio={"acoustic_piano": silence, "electric_bass": silence,
                       "cello": silence},
                drums=silence,
                skipped=[Skipped("cello", "repeats acoustic_piano")],
                detected=[Detection("acoustic_piano", 0.9, 1.8, 0.99),
                          Detection("electric_bass", 0.5, 1.0, 0.8),
                          Detection("cello", 0.3, 0.6, 0.7),
                          Detection("drums", 0.4, 0.8, 0.9)],
            )
        return Transcription(TIMING, parts={"acoustic_piano": scale()})


@pytest.fixture(autouse=True)
def vram_log(tmp_path, monkeypatch):
    """Model VRAM measured in tests stays out of the real log."""
    from transcriber.audio.models import _VramLog, models

    monkeypatch.setattr(models, "vram", _VramLog(tmp_path / "vram.json"))
    return models.vram


@pytest.fixture
def store(tmp_path) -> JobStore:
    return JobStore(tmp_path / "output")


@pytest.fixture
def pipeline() -> FakePipeline:
    return FakePipeline()


DETECTED = [
    Detection("acoustic_piano", 0.9, 1.8, 0.99),
    Detection("drums", 0.8, 1.6, 0.95),
    Detection("electric_bass", 0.5, 1.0, 0.8),
    Detection("cello", 0.2, 0.4, 0.6),
]


STYLES = {"electronic": 0.0, "rock_pop": 0.6, "jazz": 0.0, "orchestral": 0.1, "solo_piano": 0.0}


@pytest.fixture
def analyzed() -> list[str]:
    """The PE-A-Frame size of each analysis."""
    return []


@pytest.fixture
def svc(store, pipeline, analyzed) -> TranscriberService:
    return TranscriberService(
        store,
        transcribe=pipeline,
        detect_timing=lambda mix: TIMING,
        analyze=lambda mix, size: analyzed.append(size) or Analysis(list(DETECTED), dict(STYLES)),
        unload_when_idle=lambda: None,
    )


@pytest.fixture
def client(svc):
    app.dependency_overrides[service] = lambda: svc
    yield TestClient(app)
    app.dependency_overrides.clear()


@pytest.fixture
def legacy_job(store) -> str:
    """A job as saved before separation modes (URLs, `separated` flag)."""
    job_id = "0123456789ab"
    d = store.root / job_id
    d.mkdir()
    (d / "job.json").write_text(json.dumps({
        "title": "Old song", "created": 1700000000.0, "duration": 8.0,
        "fast": False, "hints": [], "engine": "muscriptor", "separated": True,
        "timing": TIMING.to_json(), "timing_version": 2,
        "parts": {"vocals": scale(low=60)},
        "originals": {"vocals": f"/files/{job_id}/vocals.wav", "piano": f"/files/{job_id}/piano.wav"},
        "skipped": [{"id": "piano", "name": "Piano", "reason": "nearly silent",
                     "original": f"/files/{job_id}/piano.wav"}],
        "mix": f"/files/{job_id}/mix.wav", "drums": f"/files/{job_id}/drums.wav",
        "programs": {"vocals": 73}, "selection": ["vocals"], "simplify": True, "version": 3,
    }))
    return job_id


def new_project(client, seconds: float = 6.0, filename: str = "song.wav") -> dict:
    """Uploads a recording: a new project."""
    r = client.post(
        "/projects", files={"file": (filename, wav_bytes(seconds), "audio/wav")}
    )
    assert r.status_code == 200, r.text
    return r.json()


def clip_of(client, project: dict, start: float = 0.0, end: float | None = None) -> dict:
    """A clip of the project (the whole recording by default)."""
    r = client.post(
        f"/projects/{project['id']}/clips",
        data={"start": str(start), "end": str(project["duration"] if end is None else end)},
    )
    assert r.status_code == 200, r.text
    return r.json()


def transcribe(client, project: dict, clip: dict, **form):
    return client.post(
        f"/projects/{project['id']}/clips/{clip['id']}/transcribe",
        data={k: str(v) for k, v in form.items()},
    )

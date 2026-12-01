"""HTTP API (FastAPI). Parses requests and maps errors; the work is in
service.py.

POST   /transcribe            audio -> notes (minutes: AI models on the GPU),
                              saved as a job, then its first sheet
POST   /jobs/{id}/transcribe  the same, reusing a saved job's recording
POST   /recordings            upload a recording: decoded into a draft, with
                              its waveform, to choose the part to transcribe
POST   /jobs/{id}/recording   a saved job's recording as a new draft
POST   /drafts/{id}/analyze   a part of it: instruments, style, and the
                              recommended way to transcribe it (seconds)
POST   /drafts/{id}/transcribe  transcribe a part of it: becomes a job
POST   /jobs/{id}/score       rebuild the sheet with other parts / simplify
                              (seconds, no AI)
POST   /jobs/{id}/instrument  remember the instrument a part is played with
GET    /steps                 post-processing steps (merge re-strikes, ...)
POST   /jobs/{id}/steps/{step}  run one on the current notes: a new version
POST   /jobs/{id}/versions/{n}/restore  make an earlier version current
GET    /jobs                  the library: every saved transcription
GET    /jobs/{id}             reopen one (its last sheet, instantly)
DELETE /jobs/{id}             delete one and its files
GET    /files/{id}/...        a job's audio and exports
GET    /instruments           instruments that can be named as hints
POST   /gpu/unload            unload every model now (also after 1 min idle)
WS     /ws/status             every 0.5 s: GPU memory/load and the running
                              task's progress

Run:  uv run uvicorn transcriber.api:app --port 8765
"""

import asyncio
from dataclasses import asdict
from functools import cache

from fastapi import (
    Depends,
    FastAPI,
    File,
    Form,
    Request,
    UploadFile,
    WebSocket,
    WebSocketDisconnect,
)
from fastapi.responses import FileResponse, JSONResponse

from .audio.models import DEVICE, GpuUnavailable, NotEnoughGpuMemory, gpu_status
from .audio.pipeline import Engine, NoNotesFound, Options, Separation
from .config import MUSCRIPTOR_MODEL, OUTPUT
from .jobs import JobNotFound, JobStore
from .notation.parts import spec_for
from .progress import Cancelled, progress
from .service import Busy, InvalidRequest, TranscriberService
from .sheet import NothingSelected

app = FastAPI(title="Transcriber")


@cache
def service() -> TranscriberService:
    """The app's service; tests override it (app.dependency_overrides)."""
    return TranscriberService(JobStore(OUTPUT))


def _error(status: int):
    async def handler(_: Request, exc: Exception):
        return JSONResponse({"detail": str(exc) or "Not found"}, status_code=status)

    return handler


app.add_exception_handler(JobNotFound, _error(404))
app.add_exception_handler(InvalidRequest, _error(400))
app.add_exception_handler(NothingSelected, _error(400))
app.add_exception_handler(NoNotesFound, _error(422))
app.add_exception_handler(NotEnoughGpuMemory, _error(503))
app.add_exception_handler(GpuUnavailable, _error(503))
app.add_exception_handler(Busy, _error(409))
app.add_exception_handler(Cancelled, _error(409))


def _options(
    engine: Engine = Form("muscriptor"),
    # none: the raw recording. stems: Demucs' six fixed stems. instruments:
    # each instrument found in it cut out and transcribed on its own.
    separation: Separation | None = Form(None),
    separate: bool = Form(False),  # deprecated: separation="stems"
    # MuScriptor: batch chunks, ~2.5x faster, slightly worse at chunk edges.
    fast: bool = Form(False),
    # Comma-separated labels the song contains, e.g. "voice,synth_lead,
    # electric_bass": looked for on the raw recording, or cut out instead of
    # detected with separation="instruments". Empty: detect them.
    instruments: str = Form(""),
) -> Options:
    return Options(
        engine=engine,
        separation=separation or ("stems" if separate else "none"),
        fast=fast,
        hints=tuple(n.strip() for n in instruments.split(",") if n.strip()),
    )


@app.get("/health")
def health():
    return {"ok": True, "device": DEVICE, "muscriptor": MUSCRIPTOR_MODEL}


@app.get("/instruments")
def list_instruments(s: TranscriberService = Depends(service)):
    return s.instruments()


@app.post("/transcribe")
def transcribe(
    file: UploadFile = File(...),
    options: Options = Depends(_options),
    simplify: bool = Form(True),
    s: TranscriberService = Depends(service),
):
    return s.transcribe_upload(file.filename, file.file, options, simplify)


@app.post("/jobs/{job_id}/transcribe")
def transcribe_again(
    job_id: str,
    options: Options = Depends(_options),
    simplify: bool = Form(True),
    s: TranscriberService = Depends(service),
):
    return s.transcribe_again(job_id, options, simplify)


@app.post("/recordings")
def open_recording(file: UploadFile = File(...), s: TranscriberService = Depends(service)):
    return s.open_upload(file.filename, file.file)


@app.post("/jobs/{job_id}/recording")
def open_job_recording(job_id: str, s: TranscriberService = Depends(service)):
    return s.open_job_recording(job_id)


@app.post("/drafts/{job_id}/analyze")
def analyze(
    job_id: str,
    start: float | None = Form(None),
    end: float | None = Form(None),
    s: TranscriberService = Depends(service),
):
    return s.analyze_draft(job_id, start, end)


@app.post("/drafts/{job_id}/transcribe")
def transcribe_draft(
    job_id: str,
    options: Options = Depends(_options),
    simplify: bool = Form(True),
    # The part of the recording to transcribe, in seconds (default: all).
    start: float | None = Form(None),
    end: float | None = Form(None),
    s: TranscriberService = Depends(service),
):
    return s.transcribe_draft(job_id, options, simplify, start, end)


@app.post("/task/cancel")
def cancel_task():
    """Stops the running analysis / transcription within seconds; its
    request then fails with 409 and nothing is saved (a draft stays, to
    retry)."""
    return {"cancelled": progress.cancel()}


@app.post("/gpu/unload")
def free_gpu(s: TranscriberService = Depends(service)):
    """Frees the GPU memory the models hold (409 while transcribing)."""
    return {"unloaded": s.free_gpu()}


@app.websocket("/ws/status")
async def status(ws: WebSocket):
    """What the GPU and the server are doing, pushed every half second."""
    await ws.accept()
    try:
        while True:
            gpu = await asyncio.to_thread(gpu_status)
            task = progress.snapshot()
            if task and task["part"]:
                task["part_name"] = spec_for(task["part"]).name
            await ws.send_json({"gpu": gpu, "task": task})
            await asyncio.sleep(0.5)
    except (WebSocketDisconnect, RuntimeError):
        pass


@app.post("/jobs/{job_id}/score")
def rescore(
    job_id: str,
    # Comma-separated part ids, e.g. "voice" for a melody-only sheet.
    parts: str = Form(...),
    simplify: bool = Form(True),
    s: TranscriberService = Depends(service),
):
    return s.rescore(job_id, [p.strip() for p in parts.split(",") if p.strip()], simplify)


@app.get("/steps")
def list_steps(s: TranscriberService = Depends(service)):
    return s.steps()


@app.post("/jobs/{job_id}/steps/{step_id}")
def run_step(job_id: str, step_id: str, s: TranscriberService = Depends(service)):
    """A post-processing step on the current notes: a new version."""
    return s.run_step(job_id, step_id)


@app.post("/jobs/{job_id}/versions/{version_id}/restore")
def restore_version(job_id: str, version_id: int, s: TranscriberService = Depends(service)):
    return s.restore_version(job_id, version_id)


@app.post("/jobs/{job_id}/instrument")
def change_instrument(
    job_id: str,
    part: str = Form(...),
    program: int = Form(...),
    s: TranscriberService = Depends(service),
):
    return {"program": s.set_instrument(job_id, part, program)}


@app.get("/files/{job_id}/{name}")
def job_file(job_id: str, name: str, s: TranscriberService = Depends(service)):
    """A job's audio or export; the URLs come in the sheet."""
    return FileResponse(s.store.file(job_id, name))


@app.get("/jobs")
def list_jobs(s: TranscriberService = Depends(service)):
    """Saved transcriptions, newest first (without their notes)."""
    return [asdict(j) for j in s.list_jobs()]


@app.get("/jobs/{job_id}")
def open_job(job_id: str, s: TranscriberService = Depends(service)):
    return s.open_job(job_id)


@app.delete("/jobs/{job_id}")
def delete_job(job_id: str, s: TranscriberService = Depends(service)):
    s.delete_job(job_id)
    return {"deleted": job_id}

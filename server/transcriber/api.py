"""HTTP API (FastAPI). Parses requests and maps errors; the work is in
service.py.

GET    /projects            every project (one per recording), newest first
POST   /projects            upload a recording: a new project (decoded, no AI)
GET    /projects/{id}       a project: waveform, clips, analyses, transcriptions
PATCH  /projects/{id}       rename it (title)
DELETE /projects/{id}       delete it with everything in it
GET    /projects/{id}/files/recording.wav  its recording, to play
POST   /projects/{id}/clips  a part of the recording (start, end, name)
PATCH  /projects/{id}/clips/{c}  rename a clip; DELETE: delete it, with its
                              analyses and transcriptions
POST   /projects/{id}/clips/{c}/analyze  instruments, style and the
                              recommended way to transcribe it (seconds)
POST   /projects/{id}/clips/{c}/transcribe  transcribe it (minutes): a new
                              transcription (optionally following an analysis)
GET    /projects/{id}/analyses/{a}  a saved analysis; PATCH renames it,
                              DELETE deletes it
PATCH  /jobs/{id}             rename a transcription
POST   /jobs/{id}/score       rebuild the sheet with other parts / simplify
                              (seconds, no AI)
POST   /jobs/{id}/instrument  remember the instrument a part is played with
GET    /steps                 post-processing steps (merge re-strikes, ...)
POST   /jobs/{id}/steps/{step}  run one on the current notes: a new version
POST   /jobs/{id}/drums       write the drums of an older job: a new version
POST   /jobs/{id}/versions/{n}/restore  make an earlier version current
GET    /jobs/{id}             reopen a transcription (its last sheet, instantly)
DELETE /jobs/{id}             delete one and its files
GET    /files/{id}/...        a job's audio and exports
GET    /instruments           instruments that can be named as hints
POST   /gpu/unload            unload every model now (also after 1 min idle)
GET    /lab                   SAM description lab experiments (docs/sam-description-lab.md)
POST   /lab                   a new one: a clip of a project and descriptions to try
GET    /lab/{id}              one, with its cuts, ratings and metrics; PATCH
                              renames it, DELETE deletes it
POST   /lab/{id}/cuts         more cuts: SAM descriptions or drums removed, of the
                              clip or of another cut
PATCH  /lab/{id}/cuts/{c}     rate a cut (1..5) and note on it; DELETE removes it
POST   /lab/{id}/run          extract the cuts not done yet (GPU task)
GET    /lab/{id}/files/{name} the clip and the cuts' audio
WS     /ws/status             every 0.5 s: GPU memory/load and the running
                              task's progress

Run:  uv run uvicorn transcriber.api:app --port 8765
"""

import asyncio
import json
from functools import cache

from fastapi import (
    Depends,
    FastAPI,
    File,
    Form,
    HTTPException,
    Request,
    UploadFile,
    WebSocket,
    WebSocketDisconnect,
)
from fastapi.responses import FileResponse, JSONResponse

from .audio.models import (
    DEVICE,
    GpuUnavailable,
    ModelUnavailable,
    NotEnoughGpuMemory,
    gpu_status,
    models,
)
from .audio.pipeline import (
    LABEL_MODES,
    Detector,
    Engine,
    Isolator,
    MuscriptorSize,
    NoNotesFound,
    Options,
    PartRequest,
    Separation,
)
from .config import DETECTOR, ISOLATOR, MUSCRIPTOR_MODEL, OUTPUT
from .jobs import JobNotFound, JobStore
from .lab import InvalidLabRequest, LabNotFound, LabService, LabStore
from .migrate import migrate_jobs
from .notation.parts import spec_for
from .parent import follow_parent
from .progress import Cancelled, progress
from .projects import ProjectNotFound
from .service import Busy, InvalidRequest, TranscriberService
from .sheet import NothingSelected

app = FastAPI(title="Transcriber")
follow_parent()


@cache
def service() -> TranscriberService:
    """The app's service; tests override it (app.dependency_overrides)."""
    s = TranscriberService(JobStore(OUTPUT))
    migrate_jobs(s.store, s.projects)
    return s


@cache
def lab() -> LabService:
    """The lab; tests override it."""
    return LabService(LabStore(OUTPUT / "lab"), service().projects)


def _error(status: int):
    async def handler(_: Request, exc: Exception):
        return JSONResponse({"detail": str(exc) or "Not found"}, status_code=status)

    return handler


app.add_exception_handler(JobNotFound, _error(404))
app.add_exception_handler(ProjectNotFound, _error(404))
app.add_exception_handler(LabNotFound, _error(404))
app.add_exception_handler(InvalidLabRequest, _error(400))
app.add_exception_handler(InvalidRequest, _error(400))
app.add_exception_handler(NothingSelected, _error(400))
app.add_exception_handler(NoNotesFound, _error(422))
app.add_exception_handler(NotEnoughGpuMemory, _error(503))
app.add_exception_handler(GpuUnavailable, _error(503))
app.add_exception_handler(ModelUnavailable, _error(503))
app.add_exception_handler(Cancelled, _error(409))


# `task`: what is running, so the app can offer to cancel it.
@app.exception_handler(Busy)
async def _busy(_: Request, exc: Busy):
    return JSONResponse({"detail": str(exc), "task": exc.task}, status_code=409)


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
    # separation="instruments": which SAM Audio cuts them out (large is the
    # cleanest; small and base load faster and fit in less VRAM).
    isolator: Isolator = Form(ISOLATOR),
    # separation="instruments": how each cut is labelled to MuScriptor,
    # "violin:own,electric_bass:none" (all: every chosen instrument, the
    # default; own: only itself; none: no labels).
    labels: str = Form(""),
    # engine="muscriptor": which size (large is the most accurate).
    muscriptor: MuscriptorSize = Form(MUSCRIPTOR_MODEL),
    # separation="instruments": the user's own parts among `instruments`, as
    # JSON [{"id", "name", "prompt", "label"}]: SAM Audio is told `prompt`,
    # MuScriptor transcribes it as `label` (null: any instrument).
    parts: str = Form(""),
) -> Options:
    return Options(
        engine=engine,
        separation=separation or ("stems" if separate else "none"),
        fast=fast,
        hints=tuple(n.strip() for n in instruments.split(",") if n.strip()),
        isolator=isolator,
        labels=_labels(labels),
        muscriptor=muscriptor,
        parts=_parts(parts),
    )


def _parts(text: str) -> tuple[PartRequest, ...]:
    if not text.strip():
        return ()
    try:
        return tuple(
            PartRequest(str(p["id"]), str(p["name"]), str(p["prompt"]), p.get("label") or None)
            for p in json.loads(text)
        )
    except (ValueError, TypeError, KeyError) as e:
        raise HTTPException(400, f"parts: expected [{{id, name, prompt, label}}]: {e}") from e


def _labels(text: str) -> tuple:
    pairs = []
    for item in filter(None, (x.strip() for x in text.split(","))):
        part, _, mode = item.partition(":")
        if mode not in LABEL_MODES:
            raise HTTPException(400, f"Unknown labels {mode!r} for {part}: use {', '.join(LABEL_MODES)}")
        pairs.append((part.strip(), mode))
    return tuple(pairs)


@app.get("/health")
def health():
    return {"ok": True, "device": DEVICE, "muscriptor": MUSCRIPTOR_MODEL}


@app.get("/instruments")
def list_instruments(s: TranscriberService = Depends(service)):
    return s.instruments()


# ------------------------------------------------------------- projects


@app.get("/projects")
def list_projects(s: TranscriberService = Depends(service)):
    return s.list_projects()


@app.post("/projects")
def create_project(file: UploadFile = File(...), s: TranscriberService = Depends(service)):
    return s.create_project(file.filename, file.file)


@app.get("/projects/{project_id}")
def get_project(project_id: str, s: TranscriberService = Depends(service)):
    return s.project(project_id)


@app.patch("/projects/{project_id}")
def rename_project(project_id: str, title: str = Form(...), s: TranscriberService = Depends(service)):
    return s.rename_project(project_id, title)


@app.delete("/projects/{project_id}")
def delete_project(project_id: str, s: TranscriberService = Depends(service)):
    s.delete_project(project_id)
    return {"deleted": project_id}


@app.get("/projects/{project_id}/files/{name}")
def project_file(project_id: str, name: str, s: TranscriberService = Depends(service)):
    return FileResponse(s.projects.file(project_id, name))


@app.post("/projects/{project_id}/clips")
def add_clip(
    project_id: str,
    start: float = Form(...),
    end: float = Form(...),
    name: str = Form(""),
    s: TranscriberService = Depends(service),
):
    """A part of the recording, in seconds; the same part again returns the
    existing clip."""
    return s.add_clip(project_id, start, end, name)


@app.patch("/projects/{project_id}/clips/{clip_id}")
def rename_clip(project_id: str, clip_id: str, name: str = Form(""), s: TranscriberService = Depends(service)):
    return s.rename_clip(project_id, clip_id, name)


@app.delete("/projects/{project_id}/clips/{clip_id}")
def delete_clip(project_id: str, clip_id: str, s: TranscriberService = Depends(service)):
    """Deletes the clip with its analyses and transcriptions."""
    s.delete_clip(project_id, clip_id)
    return {"deleted": clip_id}


@app.post("/projects/{project_id}/clips/{clip_id}/analyze")
def analyze(
    project_id: str,
    clip_id: str,
    name: str = Form(""),
    # Which PE-A-Frame listens (large is the most accurate).
    detector: Detector = Form(DETECTOR),
    s: TranscriberService = Depends(service),
):
    return s.analyze(project_id, clip_id, name, detector)


@app.post("/projects/{project_id}/clips/{clip_id}/transcribe")
def transcribe(
    project_id: str,
    clip_id: str,
    options: Options = Depends(_options),
    simplify: bool = Form(True),
    analysis: str = Form(""),  # the analysis it follows, if any
    name: str = Form(""),
    s: TranscriberService = Depends(service),
):
    return s.transcribe(project_id, clip_id, options, simplify, analysis or None, name)


@app.get("/projects/{project_id}/analyses/{analysis_id}")
def get_analysis(project_id: str, analysis_id: str, s: TranscriberService = Depends(service)):
    return s.analysis(project_id, analysis_id)


@app.patch("/projects/{project_id}/analyses/{analysis_id}")
def rename_analysis(
    project_id: str, analysis_id: str, name: str = Form(""), s: TranscriberService = Depends(service)
):
    return s.rename_analysis(project_id, analysis_id, name)


@app.delete("/projects/{project_id}/analyses/{analysis_id}")
def delete_analysis(project_id: str, analysis_id: str, s: TranscriberService = Depends(service)):
    s.delete_analysis(project_id, analysis_id)
    return {"deleted": analysis_id}


@app.patch("/jobs/{job_id}")
def rename_transcription(job_id: str, name: str = Form(""), s: TranscriberService = Depends(service)):
    return s.rename_transcription(job_id, name)


@app.post("/task/cancel")
def cancel_task():
    """Stops the running analysis / transcription within seconds; its
    request then fails with 409 and nothing is saved."""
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
            if task:
                task["model"] = models.activity()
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
def run_step(
    job_id: str,
    step_id: str,
    # The step's setting (see GET /steps), e.g. 24 dB; empty: its default.
    value: float | None = Form(None),
    s: TranscriberService = Depends(service),
):
    """A post-processing step on the current notes: a new version."""
    return s.run_step(job_id, step_id, value)


@app.post("/jobs/{job_id}/drums")
def transcribe_drums(job_id: str, s: TranscriberService = Depends(service)):
    return s.transcribe_drums(job_id)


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


@app.get("/jobs/{job_id}")
def open_job(job_id: str, s: TranscriberService = Depends(service)):
    return s.open_job(job_id)


@app.delete("/jobs/{job_id}")
def delete_job(job_id: str, s: TranscriberService = Depends(service)):
    s.delete_job(job_id)
    return {"deleted": job_id}


# ------------------------------------------------------------------ lab


@app.get("/lab")
def list_lab(lb: LabService = Depends(lab)):
    return lb.list()


@app.post("/lab")
def create_lab(
    project_id: str = Form(...),
    start: float = Form(...),
    end: float = Form(...),
    name: str = Form(""),
    isolator: Isolator = Form(ISOLATOR),
    # One description per line.
    descriptions: str = Form(""),
    lb: LabService = Depends(lab),
):
    return lb.create(project_id, start, end, name, isolator, descriptions)


@app.get("/lab/{exp_id}")
def get_lab(exp_id: str, lb: LabService = Depends(lab)):
    return lb.get(exp_id)


@app.patch("/lab/{exp_id}")
def rename_lab(exp_id: str, name: str = Form(""), lb: LabService = Depends(lab)):
    return lb.rename(exp_id, name)


@app.delete("/lab/{exp_id}")
def delete_lab(exp_id: str, lb: LabService = Depends(lab)):
    lb.delete(exp_id)
    return {"deleted": exp_id}


@app.post("/lab/{exp_id}/cuts")
def add_lab_cuts(
    exp_id: str,
    # One per line (op "sam").
    descriptions: str = Form(""),
    # The cut they're made from; empty: the clip.
    parent: str = Form(""),
    # sam: SAM cuts out each description; remove_drums: Demucs takes the
    # drums out.
    op: str = Form("sam"),
    lb: LabService = Depends(lab),
):
    return lb.add_cuts(exp_id, descriptions, parent or None, op)


@app.patch("/lab/{exp_id}/cuts/{cut_id}")
def rate_lab_cut(
    exp_id: str,
    cut_id: str,
    rating: int | None = Form(None),
    notes: str | None = Form(None),
    lb: LabService = Depends(lab),
):
    return lb.rate(exp_id, cut_id, rating, notes)


@app.delete("/lab/{exp_id}/cuts/{cut_id}")
def delete_lab_cut(exp_id: str, cut_id: str, lb: LabService = Depends(lab)):
    return lb.delete_cut(exp_id, cut_id)


@app.post("/lab/{exp_id}/run")
def run_lab(exp_id: str, lb: LabService = Depends(lab)):
    return lb.run(exp_id)


@app.get("/lab/{exp_id}/files/{name}")
def lab_file(exp_id: str, name: str, lb: LabService = Depends(lab)):
    return FileResponse(lb.store.file(exp_id, name))

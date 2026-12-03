"""Transcriptions saved before projects existed get one.

Each old job kept its own copy of the recording (input.*). Jobs whose copies
are the same file share a project; each job's part of the recording becomes
a clip of it. Runs at startup and only touches jobs without a project, so
it's safe to run again (a run cut short resumes where it stopped).
"""

import hashlib
import shutil
import time

from .audio.io import load_mix, write_wav
from .config import SR
from .jobs import Job, JobStore
from .projects import RECORDING, Clip, Project, ProjectStore, new_sub_id


def _digest(path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def migrate_jobs(store: JobStore, projects: ProjectStore, log=print) -> int:
    """Gives every job without a project one; returns how many were moved."""
    from .service import _peaks  # the waveform, drawn the same way

    orphans = [j for j in store.all() if not j.project]
    if not orphans:
        return 0
    by_digest: dict[str, str] = {}
    for p in projects.all():
        source = projects.input(p.id)
        if source is not None:
            by_digest[_digest(source)] = p.id
    moved = 0
    for job in sorted(orphans, key=lambda j: j.created):
        source = store.input(job.id) or store.path(job.id, "mix.wav")
        if not source.exists():
            log(f"migrate: {job.id} has no recording; left as it is")
            continue
        digest = _digest(source)
        project_id = by_digest.get(digest)
        if project_id is None:
            project_id = _new_project(projects, job, source, _peaks)
            by_digest[digest] = project_id
        _attach(store, projects, job, project_id, from_mix=source.name == "mix.wav")
        moved += 1
    log(f"migrate: {moved} transcriptions now belong to projects")
    return moved


def _new_project(projects: ProjectStore, job: Job, source, peaks) -> str:
    project_id = projects.create()
    try:
        shutil.copyfile(source, projects.path(project_id, f"input{source.suffix}"))
        mix = load_mix(source)
        write_wav(projects.path(project_id, RECORDING), mix)
        projects.save(
            Project(
                id=project_id,
                title=job.title,
                created=job.created,
                duration=round(mix.shape[1] / SR, 2),
                peaks=peaks(mix),
            )
        )
    except BaseException:
        projects.discard(project_id)
        raise
    return project_id


def _attach(store: JobStore, projects: ProjectStore, job: Job, project_id: str, from_mix: bool) -> None:
    """The job's part of the recording as a clip of the project (the whole
    recording when the project was made from the job's own clip)."""
    clip_id = ""

    def add(p: Project) -> None:
        nonlocal clip_id
        start, end = (0.0, p.duration) if from_mix or not job.clip else job.clip
        clip = p.find_clip(start, end)
        if clip is None:
            clip = Clip(new_sub_id(), start, end, "", time.time())
            p.clips.append(clip)
        clip_id = clip.id

    projects.update(project_id, add)
    job.project, job.clip_id = project_id, clip_id
    if from_mix:
        job.clip = None
    store.save(job)

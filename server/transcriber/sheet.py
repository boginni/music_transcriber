"""A job's notes -> the sheet the app draws and plays, plus the MusicXML and
MIDI exports. Cheap (no AI): runs on every re-score.

Response (the app's SheetModel parses it):
  {id, title, engine, separated, separation, detected: [{id, name, share,
   seconds, peak}], simplify, clip, timing, key,
   parts: [{id, name, notes, included, original, program, percussion, play}],
   skipped: [{id, name, reason, original}],
   mix, drums, score, midi, musicxml,        (file entries are /files/ URLs)
   history: {current, versions: [...]}}       (added by the service)
"""

import time
from dataclasses import asdict

from .jobs import Job, JobStore
from .notation import export
from .notation.drums import hit_events
from .notation.parts import spec_for
from .notation.score import build_score


class NothingSelected(Exception):
    pass


def build_sheet(job: Job, store: JobStore) -> dict:
    """Writes the exports and returns the sheet; bumps `job.version` (the
    caller saves the job)."""
    selected = [p for p in job.selection if p in job.parts]
    if not selected:
        raise NothingSelected("Select at least one part")
    started = time.perf_counter()
    job.version += 1
    v = job.version

    notes = {p: job.parts[p] for p in selected}
    spec = job.catalogue.spec
    score, detected_key, staves = build_score(
        notes, job.timing, job.title, job.simplify, job.catalogue
    )
    score.write("musicxml", fp=str(store.path(job.id, "score.musicxml")))
    transposes = {p: 12 for p in staves if spec(p).written_octave_up}
    percussion = frozenset(p for p in staves if spec(p).percussion)
    hits = {p: hit_events(job.parts[p], job.timing) for p in percussion}
    drawn, play = export.score_json(staves, job.timing, detected_key.sharps, transposes, hits)
    export.write_midi(play, job.programs, store.path(job.id, "score.mid"), percussion)
    print(f"  [{time.perf_counter() - started:6.1f}s] sheet ({len(selected)} parts)", flush=True)

    url = lambda name, version=None: store.url(job.id, name, version) if name else None  # noqa: E731
    return {
        "id": job.id,
        "title": job.title,
        "engine": job.engine,
        "separated": job.separation != "none",  # before `separation` existed
        "separation": job.separation,
        "detected": [
            {**asdict(d), "name": spec_for(d.id).name} for d in job.detected
        ],
        "simplify": job.simplify,
        "clip": job.clip,
        "timing": job.timing.to_json(),
        "key": f"{detected_key.tonic.name} {detected_key.mode}",
        "parts": [
            {
                "id": p,
                "name": spec(p).name,
                "notes": len(job.parts[p]),
                "included": p in staves,
                "original": url(job.stems.get(p) or (job.drums if spec(p).percussion else None)),
                "program": job.programs[p],
                "percussion": spec(p).percussion,
                # What the app synthesizes: [[start_s, end_s, midi], ...]
                "play": play.get(p),
            }
            for p in job.catalogue.order(job.parts)
        ],
        "skipped": [
            {"id": s.id, "name": spec(s.id).name, "reason": s.reason,
             "original": url(job.stems.get(s.id))}
            for s in job.skipped
        ],
        "mix": url("mix.wav"),
        "drums": url(job.drums),
        "score": drawn,
        "midi": url("score.mid", v),
        "musicxml": url("score.musicxml", v),
    }


def set_program(sheet: dict, part: str, program: int) -> None:
    """Updates a saved sheet in place after an instrument change."""
    for p in sheet["parts"]:
        if p["id"] == part:
            p["program"] = program

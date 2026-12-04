"""Projects: a recording -> clips of it -> analyses and transcriptions."""

import json

import torch

from transcriber.audio.models import NotEnoughGpuMemory
from transcriber.audio.pipeline import Transcription
from transcriber.migrate import migrate_jobs
from transcriber.projects import ProjectStore

from .conftest import TIMING, clip_of, new_project, scale, transcribe, wav_bytes


def _get(client, project: dict) -> dict:
    return client.get(f"/projects/{project['id']}").json()


def test_given_an_upload_then_a_project_with_its_waveform_and_no_ai(client, pipeline):
    p = new_project(client)

    assert p["title"] == "song"
    assert p["duration"] == 6.0
    assert 0 < len(p["peaks"]) <= 1000 and max(p["peaks"]) == 1.0
    assert client.get(p["url"]).status_code == 200  # the app plays it
    assert (p["clips"], p["analyses"], p["transcriptions"]) == ([], [], [])
    assert pipeline.calls == []
    [listed] = client.get("/projects").json()
    assert listed == {
        "id": p["id"], "title": "song", "created": p["created"], "duration": 6.0,
        "clips": 0, "analyses": 0, "transcriptions": 0,
    }


def test_given_the_same_part_twice_then_it_is_the_same_clip(client):
    p = new_project(client)

    a = clip_of(client, p, 1.5, 4.5)
    b = clip_of(client, p, 1.52, 4.49)
    whole = clip_of(client, p)

    assert a["id"] == b["id"] and (a["start"], a["end"]) == (1.5, 4.5)
    assert whole["id"] != a["id"]
    assert [c["id"] for c in _get(client, p)["clips"]] == [whole["id"], a["id"]]


def test_given_a_too_short_part_then_it_is_refused(client):
    p = new_project(client)

    r = client.post(f"/projects/{p['id']}/clips", data={"start": "2", "end": "3"})

    assert r.status_code == 400


def test_given_a_clip_when_transcribed_then_only_that_part_is_heard(client, pipeline):
    p = new_project(client)
    clip = clip_of(client, p, 1.5, 4.5)

    r = transcribe(client, p, clip, separation="none", name="first try")

    assert r.status_code == 200, r.text
    sheet = r.json()
    assert pipeline.mixes[-1].shape[1] == 3 * 44100
    assert sheet["clip"] == [1.5, 4.5]
    assert (sheet["project"], sheet["clip_id"], sheet["analysis"], sheet["name"]) == (
        p["id"], clip["id"], None, "first try",
    )
    [t] = _get(client, p)["transcriptions"]
    assert (t["id"], t["clip_id"], t["name"]) == (sheet["id"], clip["id"], "first try")
    # Reopening keeps where it belongs.
    assert client.get(f"/jobs/{sheet['id']}").json()["clip_id"] == clip["id"]


def test_given_the_whole_recording_then_a_transcription_without_a_clip_range(client, pipeline):
    p = new_project(client)

    sheet = transcribe(client, p, clip_of(client, p), separation="stems").json()

    assert sheet["clip"] is None
    assert pipeline.mixes[-1].shape[1] == 6 * 44100


def test_given_a_clip_when_analyzed_then_it_is_saved_and_can_be_reopened(client, pipeline):
    p = new_project(client)
    clip = clip_of(client, p, 0, 4)

    r = client.post(f"/projects/{p['id']}/clips/{clip['id']}/analyze", data={"name": "first look"})

    d = r.json()
    assert d["style"] == "rock_pop"
    assert d["recommended"] == {
        "separation": "instruments",
        "instruments": ["acoustic_piano", "electric_bass", "drums"],
        "reason": "ensemble",
    }
    assert d["estimate"]["raw"] > 0 and d["estimate"]["stems"] > d["estimate"]["raw"]
    assert [i["id"] for i in d["instruments"]] == [
        "acoustic_piano", "drums", "electric_bass", "cello",
    ]
    assert {i["id"]: i["suggested"] for i in d["instruments"]} == {
        "acoustic_piano": True, "drums": True, "electric_bass": True, "cello": False,
    }
    assert (d["duration"], d["clip"], d["name"]) == (4.0, clip["id"], "first look")
    assert pipeline.calls == []
    [summary] = _get(client, p)["analyses"]
    assert summary["id"] == d["id"] and summary["clip"] == clip["id"]
    assert summary["style"] == "rock_pop" and summary["recommended"] == "instruments"
    assert summary["suggested"] == ["Piano", "Bass"]
    assert client.get(f"/projects/{p['id']}/analyses/{d['id']}").json() == d


def test_given_a_detector_size_then_the_analysis_uses_and_records_it(client, analyzed):
    p = new_project(client)
    clip = clip_of(client, p)

    client.post(f"/projects/{p['id']}/clips/{clip['id']}/analyze")
    client.post(f"/projects/{p['id']}/clips/{clip['id']}/analyze", data={"detector": "small"})
    r = client.post(f"/projects/{p['id']}/clips/{clip['id']}/analyze", data={"detector": "tiny"})

    assert r.status_code == 422
    assert analyzed == ["large", "small"]
    assert [a["detector"] for a in _get(client, p)["analyses"]] == ["small", "large"]  # newest first


def test_given_instruments_chosen_from_an_analysis_then_exactly_those_are_isolated(client, pipeline):
    p = new_project(client)
    clip = clip_of(client, p)
    analysis = client.post(f"/projects/{p['id']}/clips/{clip['id']}/analyze").json()

    r = transcribe(
        client, p, clip, separation="instruments", instruments="acoustic_piano,drums",
        fast="true", analysis=analysis["id"], isolator="small",
    )

    assert r.status_code == 200, r.text
    (options,) = pipeline.calls
    assert options.hints == ("acoustic_piano", "drums") and options.fast
    assert options.isolator == "small" and options.muscriptor == "large"
    summary = _get(client, p)["transcriptions"][0]
    assert summary["isolator"] == "small" and summary["muscriptor"] == "large"
    detected = {d["id"]: d["share"] for d in r.json()["detected"]}
    assert detected == {"acoustic_piano": 0.9, "drums": 0.8}
    assert r.json()["analysis"] == analysis["id"]


def test_given_labels_per_instrument_then_they_reach_the_pipeline_and_are_kept(client, pipeline):
    p = new_project(client)

    r = transcribe(client, p, clip_of(client, p), separation="instruments",
                   instruments="violin,electric_bass", labels="violin:own,electric_bass:all")

    assert r.status_code == 200, r.text
    (options,) = pipeline.calls
    assert options.labels_for("violin") == "own" and options.labels_for("electric_bass") == "all"
    assert _get(client, p)["transcriptions"][0]["labels"] == {"Violin": "own"}  # by name

    r = transcribe(client, p, clip_of(client, p), separation="instruments",
                   instruments="violin", labels="violin:loud")
    assert r.status_code == 400


def test_given_a_muscriptor_size_then_it_is_used_and_kept(client, pipeline):
    p = new_project(client)

    transcribe(client, p, clip_of(client, p), separation="none", muscriptor="small")
    transcribe(client, p, clip_of(client, p), separation="none", engine="piano", muscriptor="small")

    assert [o.muscriptor for o in pipeline.calls] == ["small", "small"]
    # The piano model has no MuScriptor size; newest first.
    assert [t["muscriptor"] for t in _get(client, p)["transcriptions"]] == [None, "small"]


def test_given_an_unknown_isolator_then_it_is_refused(client):
    p = new_project(client)

    r = transcribe(client, p, clip_of(client, p), separation="instruments",
                   instruments="violin", isolator="huge")

    assert r.status_code == 422


def test_given_a_raw_transcription_then_no_isolator_is_recorded(client):
    p = new_project(client)

    transcribe(client, p, clip_of(client, p), separation="none", isolator="small")

    assert _get(client, p)["transcriptions"][0]["isolator"] is None


def test_given_only_drums_chosen_then_it_is_refused(client):
    p = new_project(client)

    r = transcribe(client, p, clip_of(client, p), separation="instruments", instruments="drums")

    assert r.status_code == 400
    assert _get(client, p)["transcriptions"] == []


def test_given_raw_mode_then_drums_are_not_named_to_the_engine(client, pipeline):
    p = new_project(client)

    r = transcribe(client, p, clip_of(client, p), separation="none", instruments="acoustic_piano,drums")

    assert r.status_code == 200, r.text
    assert pipeline.calls[-1].hints == ("acoustic_piano",)


def test_given_names_then_project_clip_analysis_and_transcription_can_be_renamed(client):
    p = new_project(client)
    clip = clip_of(client, p)
    analysis = client.post(f"/projects/{p['id']}/clips/{clip['id']}/analyze").json()
    sheet = transcribe(client, p, clip).json()

    assert client.patch(f"/projects/{p['id']}", data={"title": "  Queen's  Game "}).json()["title"] == "Queen's Game"
    assert client.patch(f"/projects/{p['id']}", data={"title": " "}).status_code == 400
    assert client.patch(f"/projects/{p['id']}/clips/{clip['id']}", data={"name": "intro"}).json()["name"] == "intro"
    assert client.patch(f"/projects/{p['id']}/analyses/{analysis['id']}", data={"name": "a"}).json()["name"] == "a"
    assert client.patch(f"/jobs/{sheet['id']}", data={"name": "violin only"}).json()["name"] == "violin only"

    got = _get(client, p)
    assert got["title"] == "Queen's Game"
    assert (got["clips"][0]["name"], got["analyses"][0]["name"], got["transcriptions"][0]["name"]) == (
        "intro", "a", "violin only",
    )
    assert client.get(f"/jobs/{sheet['id']}").json()["name"] == "violin only"


def test_given_an_analysis_deleted_then_its_transcriptions_stay_unlinked(client):
    p = new_project(client)
    clip = clip_of(client, p)
    analysis = client.post(f"/projects/{p['id']}/clips/{clip['id']}/analyze").json()
    sheet = transcribe(client, p, clip, analysis=analysis["id"]).json()

    assert client.delete(f"/projects/{p['id']}/analyses/{analysis['id']}").status_code == 200

    got = _get(client, p)
    assert got["analyses"] == []
    assert [t["analysis"] for t in got["transcriptions"]] == [None]
    assert client.get(f"/jobs/{sheet['id']}").json()["analysis"] is None


def test_given_a_clip_deleted_then_its_analyses_and_transcriptions_go_too(client, store):
    p = new_project(client)
    kept, gone = clip_of(client, p), clip_of(client, p, 0, 3)
    client.post(f"/projects/{p['id']}/clips/{gone['id']}/analyze")
    doomed = transcribe(client, p, gone).json()
    survivor = transcribe(client, p, kept).json()

    assert client.delete(f"/projects/{p['id']}/clips/{gone['id']}").status_code == 200

    got = _get(client, p)
    assert [c["id"] for c in got["clips"]] == [kept["id"]]
    assert got["analyses"] == []
    assert [t["id"] for t in got["transcriptions"]] == [survivor["id"]]
    assert not (store.root / doomed["id"]).exists()


def test_given_a_project_deleted_then_everything_in_it_goes(client, store):
    p = new_project(client)
    other = new_project(client)
    sheet = transcribe(client, p, clip_of(client, p)).json()
    other_sheet = transcribe(client, other, clip_of(client, other)).json()

    assert client.delete(f"/projects/{p['id']}").json() == {"deleted": p["id"]}

    assert [x["id"] for x in client.get("/projects").json()] == [other["id"]]
    assert not (store.root / sheet["id"]).exists()
    assert (store.root / other_sheet["id"]).exists()
    assert client.get(f"/projects/{p['id']}").status_code == 404


def test_given_too_little_vram_then_503_nothing_saved_and_it_can_be_retried(client, svc):
    p = new_project(client)
    clip = clip_of(client, p)

    def no_room(mix, options, log=print):
        raise NotEnoughGpuMemory("isolator needs ~11 GB of GPU memory, only 4.0 GB is free")

    real = svc._transcribe
    svc._transcribe = no_room
    r = transcribe(client, p, clip)
    assert r.status_code == 503
    assert "GPU memory" in r.json()["detail"]
    assert _get(client, p)["transcriptions"] == []

    svc._transcribe = real
    assert transcribe(client, p, clip).status_code == 200


def test_given_a_cuda_oom_then_it_becomes_a_clear_503(client, svc, store):
    def oom(mix, options, log=print) -> Transcription:
        raise torch.OutOfMemoryError("CUDA out of memory. Tried to allocate 2.00 GiB")

    svc._transcribe = oom
    p = new_project(client)
    r = transcribe(client, p, clip_of(client, p))

    assert r.status_code == 503
    assert [d.name for d in store.root.iterdir()] == ["projects"]


def test_status_socket_reports_the_task(client):
    with client.websocket_connect("/ws/status") as ws:
        msg = ws.receive_json()
    assert set(msg) == {"gpu", "task"}
    assert msg["task"] is None


def test_given_a_transcription_cancelled_then_409_and_nothing_saved(client, svc):
    from transcriber.progress import progress

    p = new_project(client)
    clip = clip_of(client, p)

    def cancelled_midway(mix, options, log):
        progress.step("transcribe")
        assert client.post("/task/cancel").json() == {"cancelled": True}
        progress.update(0.5)  # the pipeline's next report stops it

    svc._transcribe = cancelled_midway
    r = transcribe(client, p, clip, separation="none")
    assert r.status_code == 409 and "cancelled" in r.json()["detail"]
    assert _get(client, p)["transcriptions"] == []
    assert client.post("/task/cancel").json() == {"cancelled": False}  # nothing runs


def test_given_a_transcription_running_when_another_starts_then_409_names_it_and_nothing_is_saved(
    client, svc
):
    from transcriber.progress import progress

    p = new_project(client)
    clip = clip_of(client, p)
    answers = []

    def second_request_meanwhile(mix, options, log):
        progress.step("transcribe")
        answers.append(transcribe(client, p, clip, separation="none"))
        answers.append(client.post(f"/projects/{p['id']}/clips/{clip['id']}/analyze"))
        client.post("/task/cancel")  # what the app offers instead of waiting
        progress.update(0.5)

    svc._transcribe = second_request_meanwhile
    first = transcribe(client, p, clip, separation="none")

    for refused in answers:
        assert refused.status_code == 409
        assert refused.json()["task"] == p["title"]
    assert first.status_code == 409 and "task" not in first.json()  # cancelled, not busy
    assert _get(client, p)["transcriptions"] == []


def _old_job(store, job_id: str, clip, recording: bytes) -> None:
    """A transcription saved before projects: its own copy of the recording."""
    d = store.root / job_id
    d.mkdir()
    (d / "input.wav").write_bytes(recording)
    (d / "job.json").write_text(json.dumps({
        "title": "Old song", "created": 1700000000.0, "duration": 2.0, "engine": "muscriptor",
        "separation": "none", "fast": False, "hints": [], "timing": TIMING.to_json(),
        "timing_version": 2, "parts": {"acoustic_piano": scale()}, "clip": clip,
    }))


def test_given_jobs_from_before_projects_then_the_same_recording_becomes_one_project(store):
    song, other = wav_bytes(6.0), wav_bytes(3.0)
    _old_job(store, "aaaaaaaaaaaa", None, song)
    _old_job(store, "bbbbbbbbbbbb", [1.0, 4.0], song)
    _old_job(store, "cccccccccccc", None, other)
    projects = ProjectStore(store.root / "projects")

    assert migrate_jobs(store, projects, log=lambda _: None) == 3
    assert migrate_jobs(store, projects, log=lambda _: None) == 0  # once

    by_title = {p.duration: p for p in projects.all()}
    song_project = by_title[6.0]
    assert sorted((c.start, c.end) for c in song_project.clips) == [(0.0, 6.0), (1.0, 4.0)]
    a, b = store.load("aaaaaaaaaaaa"), store.load("bbbbbbbbbbbb")
    assert a.project == b.project == song_project.id
    assert song_project.clip(b.clip_id).start == 1.0
    assert store.load("cccccccccccc").project == by_title[3.0].id

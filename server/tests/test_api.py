"""The HTTP contract the Flutter app relies on (see lib/src/external)."""

from .conftest import clip_of, new_project, transcribe

SHEET_KEYS = {
    "id", "title", "engine", "separated", "separation", "detected", "simplify", "clip",
    "history", "project", "clip_id", "analysis", "name",
    "timing", "key", "parts", "skipped", "mix", "drums", "score", "midi", "musicxml",
}


def _transcribe(client, **form):
    project = new_project(client, seconds=2.0, filename="My Song.wav")
    return transcribe(client, project, clip_of(client, project), **form)


def _transcriptions(client, project_id: str) -> list[dict]:
    return client.get(f"/projects/{project_id}").json()["transcriptions"]


def test_given_a_recording_when_transcribed_raw_then_a_sheet_is_returned_and_saved(client, pipeline):
    r = _transcribe(client)

    assert r.status_code == 200, r.text
    sheet = r.json()
    assert set(sheet) == SHEET_KEYS
    assert sheet["title"] == "My Song"
    assert sheet["separation"] == "none" and sheet["separated"] is False
    assert pipeline.calls[0].separation == "none"
    [piano] = sheet["parts"]
    assert piano["id"] == "acoustic_piano" and piano["included"] is True
    assert len(piano["play"]) == 16
    assert sheet["score"]["bars"] == 4  # 16 quarter notes in 4/4
    assert client.get(sheet["mix"]).status_code == 200
    assert client.get(sheet["midi"].split("?")[0]).status_code == 200
    assert [j["id"] for j in _transcriptions(client, sheet["project"])] == [sheet["id"]]


def test_given_instrument_separation_then_isolated_parts_and_detections_are_returned(client, pipeline):
    r = _transcribe(client, separation="instruments", instruments="acoustic_piano,electric_bass")

    sheet = r.json()
    assert pipeline.calls[0].hints == ("acoustic_piano", "electric_bass")
    assert [p["id"] for p in sheet["parts"]] == ["acoustic_piano", "electric_bass"]
    assert all(p["original"].endswith(f"/{p['id']}.wav") for p in sheet["parts"])
    assert sheet["drums"].endswith("/drums.wav")
    assert sheet["skipped"][0]["reason"] == "repeats acoustic_piano"
    assert [d["name"] for d in sheet["detected"]] == ["Piano", "Bass"]  # the chosen ones
    [job] = _transcriptions(client, sheet["project"])
    assert job["separation"] == "instruments"
    assert job["hints"] == ["Piano", "Bass"]


def test_given_the_old_separate_flag_then_demucs_stems_are_used(client, pipeline):
    _transcribe(client, separate="true")

    assert pipeline.calls[0].separation == "stems"


def test_given_an_unknown_instrument_hint_then_400_and_no_job_left(client, store):
    r = _transcribe(client, instruments="kazoo")

    assert r.status_code == 400
    assert "kazoo" in r.json()["detail"]
    assert [d.name for d in store.root.iterdir()] == ["projects"]


def test_given_an_undecodable_upload_then_400_and_no_project_left(client, store):
    r = client.post("/projects", files={"file": ("x.mp3", b"not audio", "audio/mpeg")})

    assert r.status_code == 400
    assert client.get("/projects").json() == []
    assert list((store.root / "projects").iterdir()) == []


def test_given_a_saved_job_when_rescored_and_instrument_changed_then_reopening_keeps_both(client):
    sheet = _transcribe(client, separation="instruments", instruments="acoustic_piano,electric_bass").json()
    job_id = sheet["id"]

    rescored = client.post(f"/jobs/{job_id}/score", data={"parts": "electric_bass", "simplify": "false"})
    assert rescored.status_code == 200
    assert [p["included"] for p in rescored.json()["parts"]] == [False, True]

    assert client.post(f"/jobs/{job_id}/instrument", data={"part": "electric_bass", "program": "34"}).json() == {"program": 34}

    reopened = client.get(f"/jobs/{job_id}").json()
    assert reopened["simplify"] is False
    assert {p["id"]: p["program"] for p in reopened["parts"]}["electric_bass"] == 34


def test_given_a_job_saved_by_an_older_version_when_opened_then_the_sheet_is_rebuilt(client, legacy_job):
    sheet = client.get(f"/jobs/{legacy_job}").json()

    assert sheet["separation"] == "stems"
    assert sheet["parts"][0]["original"] == f"/files/{legacy_job}/vocals.wav"
    assert sheet["skipped"][0]["original"] == f"/files/{legacy_job}/piano.wav"
    assert sheet["drums"] == f"/files/{legacy_job}/drums.wav"


def test_given_bad_requests_then_errors_map_to_status_codes(client, legacy_job):
    assert client.get("/jobs/ffffffffffff").status_code == 404
    assert client.post(f"/jobs/{legacy_job}/score", data={"parts": "nope"}).status_code == 400
    assert client.post(f"/jobs/{legacy_job}/instrument", data={"part": "vocals", "program": "200"}).status_code == 400
    assert client.post(f"/jobs/{legacy_job}/instrument", data={"part": "nope", "program": "1"}).status_code == 404
    assert client.get("/projects/ffffffffffff").status_code == 404


def test_given_a_job_when_deleted_then_its_folder_is_gone(client, store, legacy_job):
    assert client.delete(f"/jobs/{legacy_job}").json() == {"deleted": legacy_job}
    assert not (store.root / legacy_job).exists()


def test_given_idle_gpu_when_freed_then_the_models_are_unloaded(client):
    r = client.post("/gpu/unload")

    assert r.status_code == 200
    assert isinstance(r.json()["unloaded"], list)

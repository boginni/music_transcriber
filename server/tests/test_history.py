"""Post-processing steps and the editing history of a job."""

from .conftest import clip_of, new_project, scale, transcribe


def _transcribed(client) -> dict:
    project = new_project(client, seconds=2.0)
    return transcribe(client, project, clip_of(client, project)).json()


def _job(client, store, **parts) -> str:
    """A transcribed job, its notes replaced by `parts`."""
    sheet = _transcribed(client)
    job = store.load(sheet["id"])
    job.parts = parts
    job.selection = list(parts)
    job.programs = {p: 0 for p in parts}
    store.save(job)
    # Its history starts over from these notes.
    import shutil

    shutil.rmtree(store.path(job.id, "versions"))
    return sheet["id"]


def test_given_a_new_transcription_then_its_history_starts_with_it(client):
    sheet = _transcribed(client)

    assert sheet["history"]["current"] == 1
    (v,) = sheet["history"]["versions"]
    assert (v["step"], v["parent"], v["notes"]) == ("transcription", None, {"acoustic_piano": 16})


def test_given_doubled_notes_when_removed_then_a_new_version_and_restore_brings_them_back(
    client, store
):
    piano = scale(count=16)
    bass = scale(count=8) + scale(start_s=20, low=28, count=8)  # 8 double the piano
    job_id = _job(client, store, acoustic_piano=piano, electric_bass=bass)

    after = client.post(f"/jobs/{job_id}/steps/remove_doubled").json()

    history = after["history"]
    assert history["current"] == 2
    v2 = history["versions"][-1]
    assert (v2["step"], v2["parent"]) == ("remove_doubled", 1)
    assert v2["changed"] == {"electric_bass": -8}
    assert {p["id"]: p["notes"] for p in after["parts"]}["electric_bass"] == 8

    back = client.post(f"/jobs/{job_id}/versions/1/restore").json()
    assert back["history"]["current"] == 1
    assert {p["id"]: p["notes"] for p in back["parts"]}["electric_bass"] == 16

    # a step from an older version branches from it
    again = client.post(f"/jobs/{job_id}/steps/remove_doubled").json()
    assert again["history"]["versions"][-1]["parent"] == 1
    assert again["history"]["current"] == 3


def test_given_the_steps_then_they_are_listed_and_unknown_ones_refused(client):
    ids = [s["id"] for s in client.get("/steps").json()]

    assert ids == ["merge_restrikes", "remove_doubled", "remove_quiet", "remove_strays"]
    steps = {s["id"]: s for s in client.get("/steps").json()}
    assert steps["remove_doubled"]["setting"] is None
    assert steps["remove_strays"]["setting"]["default"] == 2
    assert client.post("/jobs/0123456789ab/steps/nope").status_code in (400, 404)


def test_given_a_job_without_history_when_reopened_then_it_gets_one(client, legacy_job):
    sheet = client.get(f"/jobs/{legacy_job}").json()

    assert sheet["history"]["current"] == 1
    assert sheet["history"]["versions"][0]["step"] == "transcription"


def test_given_a_stray_note_when_removed_with_a_setting_then_its_value_is_used(client, store):
    melody = scale(count=14)  # two octaves from C3
    stray = {"onset_time": 9.0, "offset_time": 9.4, "midi_note": 48 + 12 * 5}
    job_id = _job(client, store, violin=[*melody, stray])

    loose = client.post(f"/jobs/{job_id}/steps/remove_strays", data={"value": "4"}).json()
    assert loose["history"]["versions"][-1]["changed"] == {}

    strict = client.post(f"/jobs/{job_id}/steps/remove_strays").json()  # default: 2
    assert strict["history"]["versions"][-1]["changed"] == {"violin": -1}


def test_given_a_gpu_task_running_when_a_step_runs_then_it_is_done_beside_it(client, store):
    from transcriber.progress import Step, progress

    job_id = _job(client, store, violin=scale(count=14))
    progress.begin("Another song", [Step("transcribe")])
    try:
        after = client.post(f"/jobs/{job_id}/steps/remove_strays")

        assert after.status_code == 200
        assert progress.running() == "Another song"
    finally:
        progress.end()

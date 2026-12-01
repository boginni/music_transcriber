"""Open a recording -> choose a part (and instruments) -> transcribe it."""

import torch

from transcriber.audio.models import NotEnoughGpuMemory
from transcriber.audio.pipeline import Transcription

from .conftest import wav_bytes


def _open(client, seconds: float = 6.0) -> dict:
    r = client.post(
        "/recordings", files={"file": ("song.wav", wav_bytes(seconds), "audio/wav")}
    )
    assert r.status_code == 200, r.text
    return r.json()


def test_given_an_upload_when_opened_then_its_waveform_comes_back_without_ai(client, pipeline):
    rec = _open(client)

    assert rec["title"] == "song"
    assert rec["duration"] == 6.0
    assert 0 < len(rec["peaks"]) <= 1000 and max(rec["peaks"]) == 1.0
    assert client.get(rec["url"]).status_code == 200  # the app previews it
    assert pipeline.calls == []
    assert client.get("/jobs").json() == []  # a draft isn't in the library


def test_given_a_part_chosen_when_transcribed_then_only_that_part_is_heard(client, pipeline):
    rec = _open(client)

    r = client.post(
        f"/drafts/{rec['id']}/transcribe",
        data={"separation": "none", "start": "1.5", "end": "4.5"},
    )

    assert r.status_code == 200, r.text
    assert pipeline.mixes[-1].shape[1] == 3 * 44100
    assert r.json()["clip"] == [1.5, 4.5]
    (job,) = client.get("/jobs").json()
    assert job["clip"] == [1.5, 4.5]
    # done: it's a job now, not a draft
    assert client.post(f"/drafts/{rec['id']}/transcribe", data={}).status_code == 404


def test_given_no_part_chosen_then_the_whole_recording_without_a_clip(client, pipeline):
    rec = _open(client)

    r = client.post(f"/drafts/{rec['id']}/transcribe", data={"separation": "stems"})

    assert r.json()["clip"] is None
    assert pipeline.mixes[-1].shape[1] == 6 * 44100


def test_given_a_too_short_part_then_it_is_refused(client):
    rec = _open(client)

    r = client.post(f"/drafts/{rec['id']}/transcribe", data={"start": "2", "end": "3"})

    assert r.status_code == 400


def test_given_a_part_when_analyzed_then_instruments_style_and_a_plan_are_offered(
    client, pipeline
):
    rec = _open(client)

    r = client.post(f"/drafts/{rec['id']}/analyze", data={"start": "0", "end": "4"})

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
    assert d["instruments"][0]["name"] == "Piano"
    assert d["duration"] == 4.0
    assert d["estimate"]["isolate"] > 0 and d["estimate"]["fixed"] > 0
    assert pipeline.calls == []


def test_given_instruments_chosen_then_exactly_those_are_isolated(client, pipeline):
    rec = _open(client)
    client.post(f"/drafts/{rec['id']}/analyze")

    r = client.post(
        f"/drafts/{rec['id']}/transcribe",
        data={"separation": "instruments", "instruments": "acoustic_piano,drums", "fast": "true"},
    )

    assert r.status_code == 200, r.text
    (options,) = pipeline.calls
    assert options.separation == "instruments"
    assert options.hints == ("acoustic_piano", "drums")
    assert options.fast
    detected = {d["id"]: d["share"] for d in r.json()["detected"]}
    assert detected == {"acoustic_piano": 0.9, "drums": 0.8}


def test_given_only_drums_chosen_then_it_is_refused(client):
    rec = _open(client)

    r = client.post(
        f"/drafts/{rec['id']}/transcribe",
        data={"separation": "instruments", "instruments": "drums"},
    )

    assert r.status_code == 400


def test_given_a_saved_job_when_reopened_then_a_new_draft_of_its_recording(client):
    rec = _open(client)
    client.post(f"/drafts/{rec['id']}/transcribe", data={"start": "0", "end": "3"})

    again = client.post(f"/jobs/{rec['id']}/recording").json()

    assert again["id"] != rec["id"]
    assert again["duration"] == 6.0  # the whole recording, not the clip


def test_given_too_little_vram_then_503_and_the_draft_can_be_retried(client, svc):
    rec = _open(client)

    def no_room(mix, options, log=print):
        raise NotEnoughGpuMemory("isolator needs ~11 GB of GPU memory, only 4.0 GB is free")

    real = svc._transcribe
    svc._transcribe = no_room
    r = client.post(f"/drafts/{rec['id']}/transcribe", data={})
    assert r.status_code == 503
    assert "GPU memory" in r.json()["detail"]

    svc._transcribe = real
    assert client.post(f"/drafts/{rec['id']}/transcribe", data={}).status_code == 200


def test_given_a_cuda_oom_then_it_becomes_a_clear_503(client, svc):
    def oom(mix, options, log=print) -> Transcription:
        raise torch.OutOfMemoryError("CUDA out of memory. Tried to allocate 2.00 GiB")

    svc._transcribe = oom
    r = client.post("/transcribe", files={"file": ("a.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 503
    assert client.get("/jobs").json() == []


def test_status_socket_reports_the_task(client):
    with client.websocket_connect("/ws/status") as ws:
        msg = ws.receive_json()
    assert set(msg) == {"gpu", "task"}
    assert msg["task"] is None


def test_given_raw_mode_then_drums_are_not_named_to_the_engine(client, pipeline):
    rec = _open(client)

    r = client.post(
        f"/drafts/{rec['id']}/transcribe",
        data={"separation": "none", "instruments": "acoustic_piano,drums"},
    )

    assert r.status_code == 200, r.text
    assert pipeline.calls[-1].hints == ("acoustic_piano",)


def test_given_a_transcription_cancelled_then_409_nothing_saved_and_the_draft_stays(client, svc):
    from transcriber.progress import progress

    rec = _open(client)
    real = svc._transcribe

    def cancelled_midway(mix, options, log):
        progress.step("transcribe")
        assert client.post("/task/cancel").json() == {"cancelled": True}
        progress.update(0.5)  # the pipeline's next report stops it

    svc._transcribe = cancelled_midway
    r = client.post(f"/drafts/{rec['id']}/transcribe", data={"separation": "none"})
    assert r.status_code == 409 and "cancelled" in r.json()["detail"]
    assert client.get("/jobs").json() == []
    assert client.post("/task/cancel").json() == {"cancelled": False}  # nothing runs

    svc._transcribe = real
    assert client.post(f"/drafts/{rec['id']}/transcribe", data={}).status_code == 200

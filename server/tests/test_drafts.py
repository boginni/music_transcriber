"""Detect -> the user chooses -> isolate + transcribe only those."""

from transcriber.audio.models import NotEnoughGpuMemory
from transcriber.audio.pipeline import Transcription

from .conftest import wav_bytes


def _detect(client) -> dict:
    r = client.post("/detect", files={"file": ("song.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 200, r.text
    return r.json()


def test_given_an_upload_when_detected_then_instruments_come_back_without_transcribing(
    client, pipeline
):
    draft = _detect(client)

    assert draft["title"] == "song"
    assert [i["id"] for i in draft["instruments"]] == [
        "acoustic_piano", "drums", "electric_bass", "cello",
    ]
    assert {i["id"]: i["suggested"] for i in draft["instruments"]} == {
        "acoustic_piano": True, "drums": True, "electric_bass": True, "cello": False,
    }
    assert draft["instruments"][0]["name"] == "Piano"
    assert draft["estimate"]["isolate"] > 0 and draft["estimate"]["fixed"] > 0
    assert pipeline.calls == []
    assert client.get("/jobs").json() == []  # a draft isn't in the library


def test_given_a_draft_when_transcribed_then_exactly_the_chosen_ones_are_isolated(
    client, pipeline
):
    draft = _detect(client)

    r = client.post(
        f"/drafts/{draft['id']}/transcribe",
        data={"instruments": "acoustic_piano,drums", "fast": "true"},
    )

    assert r.status_code == 200, r.text
    (options,) = pipeline.calls
    assert options.separation == "instruments"
    assert options.hints == ("acoustic_piano", "drums")
    assert options.fast
    assert r.json()["id"] == draft["id"]
    assert [d["id"] for d in r.json()["detected"]] == ["acoustic_piano", "drums"]
    assert [j["id"] for j in client.get("/jobs").json()] == [draft["id"]]
    # done: it's a job now, not a draft
    assert client.post(f"/drafts/{draft['id']}/transcribe",
                       data={"instruments": "acoustic_piano"}).status_code == 404


def test_given_only_drums_chosen_then_it_is_refused(client):
    draft = _detect(client)

    r = client.post(f"/drafts/{draft['id']}/transcribe", data={"instruments": "drums"})

    assert r.status_code == 400


def test_given_a_saved_job_when_detected_again_then_a_new_draft_of_its_recording(client):
    draft = _detect(client)
    client.post(f"/drafts/{draft['id']}/transcribe", data={"instruments": "acoustic_piano"})

    again = client.post(f"/jobs/{draft['id']}/detect").json()

    assert again["id"] != draft["id"]
    assert again["title"] == "song"


def test_given_too_little_vram_then_503_and_the_draft_can_be_retried(client, svc):
    draft = _detect(client)

    def no_room(mix, options, log=print):
        raise NotEnoughGpuMemory("isolator needs ~11 GB of GPU memory, only 4.0 GB is free")

    real = svc._transcribe
    svc._transcribe = no_room
    r = client.post(f"/drafts/{draft['id']}/transcribe", data={"instruments": "acoustic_piano"})
    assert r.status_code == 503
    assert "GPU memory" in r.json()["detail"]

    svc._transcribe = real
    r = client.post(f"/drafts/{draft['id']}/transcribe", data={"instruments": "acoustic_piano"})
    assert r.status_code == 200


def test_given_a_cuda_oom_then_it_becomes_a_clear_503(client, svc):
    import torch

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

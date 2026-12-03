"""The SAM description lab: experiments, extraction, metrics, ratings."""

import numpy as np
import pytest

from transcriber.api import app, lab
from transcriber.config import SR
from transcriber.lab import LabService, LabStore, measure
from transcriber.progress import Cancelled

from .conftest import new_project


@pytest.fixture
def isolated():
    """The descriptions extracted, in order."""
    return []


@pytest.fixture
def lab_client(client, svc, store, isolated):
    def isolate(mix, description, size):
        isolated.append((description, size))
        if description == "broken":
            raise RuntimeError("SAM failed")
        if description == "cancel me":
            raise Cancelled("cancelled")
        # A fake cut: the clip at a level of its own.
        return mix * (0.5 if "guitar" in description else 0.1)

    def drumless(audio):
        isolated.append(("remove drums", None))
        return audio * 0.8

    service = LabService(LabStore(store.root / "lab"), svc.projects, isolate, lambda: None, drumless)
    app.dependency_overrides[lab] = lambda: service
    yield client
    app.dependency_overrides.pop(lab, None)


def _experiment(client, descriptions="distorted electric guitar\nthe lead melody\n\nthe lead melody"):
    project = new_project(client, seconds=4.0)
    return client.post(
        "/lab",
        data={"project_id": project["id"], "start": "1", "end": "3", "isolator": "small",
              "descriptions": descriptions},
    )


def test_given_a_clip_and_descriptions_when_created_then_one_pending_cut_each(lab_client):
    exp = _experiment(lab_client).json()

    assert [c["description"] for c in exp["cuts"]] == ["distorted electric guitar", "the lead melody"]
    assert {c["status"] for c in exp["cuts"]} == {"pending"}
    assert (exp["start"], exp["end"], exp["isolator"]) == (1, 3, "small")
    clip = lab_client.get(exp["clip_url"])
    assert clip.status_code == 200
    assert [e["id"] for e in lab_client.get("/lab").json()] == [exp["id"]]


def test_given_an_experiment_when_run_then_cuts_are_extracted_and_measured(lab_client, isolated):
    exp = _experiment(lab_client).json()

    done = lab_client.post(f"/lab/{exp['id']}/run").json()

    assert isolated == [("distorted electric guitar", "small"), ("the lead melody", "small")]
    guitar, melody = done["cuts"]
    assert guitar["status"] == "done" and lab_client.get(guitar["url"]).status_code == 200
    assert guitar["metrics"]["level_db"] == pytest.approx(-6.0, abs=0.1)
    assert melody["metrics"]["level_db"] == pytest.approx(-20.0, abs=0.1)
    # Both are the clip scaled: the same waveform.
    assert guitar["metrics"]["closest"]["id"] == melody["id"]
    assert guitar["metrics"]["closest"]["correlation"] == pytest.approx(1.0)

    # Only new descriptions run next time.
    isolated.clear()
    lab_client.post(f"/lab/{exp['id']}/cuts", data={"descriptions": "the lead melody\nbass"})
    again = lab_client.post(f"/lab/{exp['id']}/run").json()
    assert isolated == [("bass", "small")]
    assert len(again["cuts"]) == 3


def test_given_a_failing_description_then_the_others_still_run(lab_client):
    exp = _experiment(lab_client, "broken\nguitar").json()

    done = lab_client.post(f"/lab/{exp['id']}/run").json()

    assert [(c["status"], c["error"]) for c in done["cuts"]] == [("failed", "SAM failed"), ("done", "")]


def test_given_a_cancel_then_finished_cuts_are_kept(lab_client):
    exp = _experiment(lab_client, "guitar\ncancel me").json()

    assert lab_client.post(f"/lab/{exp['id']}/run").status_code == 409

    cuts = lab_client.get(f"/lab/{exp['id']}").json()["cuts"]
    assert [c["status"] for c in cuts] == ["done", "pending"]


def test_given_a_cut_when_rated_and_noted_then_it_is_kept(lab_client):
    exp = _experiment(lab_client).json()
    cut = exp["cuts"][0]["id"]

    lab_client.patch(f"/lab/{exp['id']}/cuts/{cut}", data={"rating": "4"})
    rated = lab_client.patch(f"/lab/{exp['id']}/cuts/{cut}", data={"notes": "crunch, no bass"}).json()

    assert (rated["cuts"][0]["rating"], rated["cuts"][0]["notes"]) == (4, "crunch, no bass")
    assert lab_client.patch(f"/lab/{exp['id']}/cuts/{cut}", data={"rating": "9"}).status_code == 400
    removed = lab_client.delete(f"/lab/{exp['id']}/cuts/{cut}").json()
    assert len(removed["cuts"]) == 1


def test_given_bad_clips_then_they_are_refused(lab_client):
    project = new_project(lab_client, seconds=4.0)
    short = {"project_id": project["id"], "start": "1", "end": "1.5", "descriptions": "x"}
    assert lab_client.post("/lab", data=short).status_code == 400
    assert lab_client.get("/lab/0123456789ab").status_code == 404


def test_given_cuts_then_bands_and_copies_are_measured():
    t = np.arange(SR) / SR
    low = np.sin(2 * np.pi * 100 * t)
    high = np.sin(2 * np.pi * 2000 * t)
    clip = np.stack([low + high] * 2)

    m = measure(clip, {"a": ("low", np.stack([low] * 2)), "b": ("high", np.stack([high] * 2)),
                       "c": ("low again", np.stack([low * 0.5] * 2))})

    assert m["a"]["bands"][0] == pytest.approx(100, abs=1) and m["a"]["bands"][2] < 1
    assert m["b"]["bands"][2] == pytest.approx(100, abs=1)
    assert m["a"]["closest"]["id"] == "c"


def test_given_cuts_of_cuts_then_parents_run_first_and_feed_their_children(lab_client, isolated):
    exp = _experiment(lab_client, "violin").json()
    eid = exp["id"]
    # Added before its source exists in order: the drumless clip, then a
    # guitar cut of it.
    drumless = lab_client.post(f"/lab/{eid}/cuts", data={"op": "remove_drums"}).json()["cuts"][-1]
    assert (drumless["parent"], drumless["op"]) == (None, "remove_drums")
    guitar = lab_client.post(
        f"/lab/{eid}/cuts", data={"descriptions": "metal guitar", "parent": drumless["id"]}
    ).json()["cuts"][-1]

    done = lab_client.post(f"/lab/{eid}/run").json()

    assert [d for d, _ in isolated] == ["violin", "remove drums", "metal guitar"]
    by_id = {c["id"]: c for c in done["cuts"]}
    assert by_id[guitar["id"]]["status"] == "done"
    # The clip x 0.8 x 0.5: measured against the original clip.
    assert by_id[guitar["id"]]["metrics"]["level_db"] == pytest.approx(-7.96, abs=0.1)
    # The same operation twice isn't added again.
    again = lab_client.post(f"/lab/{eid}/cuts", data={"op": "remove_drums"}).json()
    assert len(again["cuts"]) == 3

    # Deleting a cut deletes what was made from it.
    left = lab_client.delete(f"/lab/{eid}/cuts/{drumless['id']}").json()
    assert [c["description"] for c in left["cuts"]] == ["violin"]


def test_given_a_failed_source_then_its_children_fail_too(lab_client):
    exp = _experiment(lab_client, "broken").json()
    eid = exp["id"]
    broken = exp["cuts"][0]["id"]
    lab_client.post(f"/lab/{eid}/cuts", data={"descriptions": "guitar", "parent": broken})

    done = lab_client.post(f"/lab/{eid}/run").json()

    assert [(c["status"], c["error"]) for c in done["cuts"]] == [
        ("failed", "SAM failed"), ("failed", "Its source failed"),
    ]
    assert lab_client.post(f"/lab/{eid}/cuts", data={"op": "nope"}).status_code == 400
    assert lab_client.post(f"/lab/{eid}/cuts", data={"descriptions": "x", "parent": "nope"}).status_code == 404

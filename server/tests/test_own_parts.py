"""The user's own parts: any description for SAM Audio, transcribed as a
MuScriptor instrument or as any instrument, under their own name."""

import json

import numpy as np
from fastapi.testclient import TestClient

from transcriber.api import app, service
from transcriber.audio.instruments import Analysis
from transcriber.audio.pipeline import Options, PartRequest, Transcription
from transcriber.service import TranscriberService

from .conftest import DETECTED, STYLES, TIMING, clip_of, new_project, scale, transcribe

GUITAR_2 = PartRequest("guitar_2", "Rhythm guitar", "the guitar on the left", "distorted_electric_guitar")
STRINGS = PartRequest("strings", "Strings", "string section playing chords", None)


def test_given_own_parts_then_sam_gets_their_words_and_muscriptor_their_labels(monkeypatch):
    from transcriber.audio import pipeline

    level = {"violin": 0.5, "the guitar on the left": 0.25, "string section playing chords": 0.75}
    asked, told = [], {}

    def isolate(mix, prompt, size):
        asked.append(prompt)
        return np.full((2, 44100), level[prompt], np.float32)

    def muscriptor(audio, fast=False, labels=None, size="large", drums=False):
        told[float(audio[0, 0])] = labels
        return {(labels or ["string_ensemble"])[0]: scale(count=pipeline.MIN_PART_NOTES)}

    monkeypatch.setattr(pipeline, "detect_timing", lambda mix: TIMING)
    monkeypatch.setattr(pipeline.instruments, "isolate_text", isolate)
    monkeypatch.setattr(pipeline.engines, "muscriptor_notes", muscriptor)

    result = pipeline.transcribe(
        np.ones((2, 44100), np.float32),
        Options(
            separation="instruments",
            hints=("violin", "guitar_2", "strings"),
            parts=(GUITAR_2, STRINGS),
        ),
        log=print,
    )

    assert asked == ["violin", "the guitar on the left", "string section playing chords"]
    assert told == {
        0.5: ["violin", "distorted_electric_guitar"],
        0.25: ["distorted_electric_guitar", "violin"],
        0.75: None,  # any instrument: every note it finds is the strings'
    }
    assert set(result.parts) == {"violin", "guitar_2", "strings"}


def _own_parts_service(store) -> TranscriberService:
    def pipeline(mix, options: Options, log=print) -> Transcription:
        return Transcription(TIMING, parts={h: scale(count=16) for h in options.hints})

    return TranscriberService(
        store,
        transcribe=pipeline,
        detect_timing=lambda mix: TIMING,
        analyze=lambda mix, size: Analysis(list(DETECTED), dict(STYLES)),
        unload_when_idle=lambda: None,
    )


def _with_own_parts(store, **form):
    app.dependency_overrides[service] = lambda: _own_parts_service(store)
    try:
        client = TestClient(app)
        project = new_project(client, seconds=2.0)
        r = transcribe(client, project, clip_of(client, project), separation="instruments", **form)
        return client, r
    finally:
        app.dependency_overrides.clear()


def _parts_json(*parts: PartRequest) -> str:
    return json.dumps([
        {"id": p.id, "name": p.name, "prompt": p.prompt, "label": p.label} for p in parts
    ])


def test_given_own_parts_then_the_sheet_names_them_and_plays_them_as_their_label(store):
    _, r = _with_own_parts(
        store,
        instruments="violin,guitar_2,strings",
        parts=_parts_json(GUITAR_2, STRINGS),
    )

    assert r.status_code == 200, r.text
    parts = {p["id"]: p for p in r.json()["parts"]}
    assert (parts["guitar_2"]["name"], parts["guitar_2"]["program"]) == ("Rhythm guitar", 30)
    assert (parts["strings"]["name"], parts["strings"]["program"]) == ("Strings", 0)
    assert parts["violin"]["name"] == "Violin"
    # Written where their instrument would be (guitars above strings); any
    # instrument goes last.
    assert list(parts) == ["guitar_2", "violin", "strings"]
    job = store.load(r.json()["id"])
    assert job.own_parts["guitar_2"]["prompt"] == "the guitar on the left"


def test_given_two_parts_transcribed_as_one_instrument_then_both_are_kept(store):
    guitar_1 = PartRequest("guitar_1", "Guitar 1", "lead guitar", "distorted_electric_guitar")

    _, r = _with_own_parts(
        store,
        instruments="guitar_1,guitar_2",
        parts=_parts_json(guitar_1, GUITAR_2),
    )

    assert [p["name"] for p in r.json()["parts"]] == ["Guitar 1", "Rhythm guitar"]


def test_given_bad_own_parts_then_they_are_refused(store):
    cases = [
        (PartRequest("violin", "Violin", "violin", None), "violin"),  # a preset's id
        (PartRequest("Guitar 2", "G", "guitar", None), "Guitar 2"),  # not an id
        (PartRequest("synth", "Synth", "", None), "synth"),  # no description
        (PartRequest("synth", "Synth", "synth", "kazoo"), "synth"),  # unknown label
        (PartRequest("synth", "Synth", "synth", None), "violin"),  # not among the instruments
    ]
    for part, instruments in cases:
        _, r = _with_own_parts(store, instruments=instruments, parts=_parts_json(part))
        assert r.status_code == 400, part

    _, r = _with_own_parts(store, instruments="violin", parts="[{nope")
    assert r.status_code == 400

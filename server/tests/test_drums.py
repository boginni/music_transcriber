"""Drum hits: transcribed on their own pass, written on a percussion staff,
played with their General MIDI drum keys."""

import mido
import numpy as np
from fastapi.testclient import TestClient

from transcriber.api import app, service
from transcriber.audio.instruments import Analysis
from transcriber.notation import export
from transcriber.notation.drums import hit_events
from transcriber.notation.score import build_score
from transcriber.service import TranscriberService

from .conftest import DETECTED, STYLES, TIMING, clip_of, new_project, scale, transcribe

KICK, SNARE, HAT, CRASH = 36, 38, 42, 49


def _hit(t: float, key: int) -> dict:
    return {"onset_time": t, "offset_time": t + 0.03, "midi_note": key}


def _rock_beat(bars: int = 2) -> list[dict]:
    """Eighth-note hi-hat, kick on 1 and 3, snare on 2 and 4 (0.5 s a beat)."""
    hits = []
    for b in range(bars * 4):
        t = b * 0.5
        hits += [_hit(t, HAT), _hit(t + 0.25, HAT)]
        hits.append(_hit(t, KICK if b % 2 == 0 else SNARE))
    return hits


def _drum_staff(score: dict) -> dict:
    return next(s for s in score["staves"] if s["part"] == "drums")


def test_given_a_rock_beat_then_it_is_written_in_eighths_on_a_percussion_staff():
    score, k, staves = build_score({"drums": _rock_beat()}, TIMING, "beat", simplify=True)

    drawn, play = export.score_json(
        staves, TIMING, k.sharps, {}, {"drums": hit_events(_rock_beat(), TIMING)}
    )

    staff = _drum_staff(drawn)
    assert staff["clef"] == "percussion"
    first_bar = staff["measures"][0]
    assert [el["d"] for el in first_bar] == [0.5] * 8
    beat_one = {(n[0], n[1], n[5]) for n in first_bar[0]["notes"]}
    assert beat_one == {(3, 4, ""), (4, 5, "x")}  # kick F4, hi-hat G5 with an x head
    beat_two = {(n[0], n[1], n[5]) for n in first_bar[2]["notes"]}
    assert beat_two == {(0, 5, ""), (4, 5, "x")}  # snare C5
    assert {e[2] for e in play["drums"]} == {KICK, SNARE, HAT}
    assert play["drums"][0][:2] == [0.0, 0.2]


def test_given_drums_beside_a_piano_then_the_key_is_the_pianos_alone():
    piano = scale(count=16)
    _, alone, _ = build_score({"acoustic_piano": piano}, TIMING, "t", simplify=False)

    _, with_drums, _ = build_score(
        {"acoustic_piano": piano, "drums": _rock_beat() + [_hit(0.1, 61), _hit(0.2, 70)]},
        TIMING, "t", simplify=False,
    )

    assert with_drums == alone


def test_given_drums_when_exported_to_midi_then_they_play_on_the_percussion_channel(tmp_path):
    play = {"acoustic_piano": [[0.0, 0.5, 60]], "drums": [[0.0, 0.2, KICK]]}

    export.write_midi(play, {"acoustic_piano": 0, "drums": 0}, tmp_path / "s.mid", frozenset({"drums"}))

    channels = {
        t.name: {m.channel for m in t if m.type == "note_on"}
        for t in mido.MidiFile(tmp_path / "s.mid").tracks
    }
    assert channels == {"acoustic_piano": {0}, "drums": {9}}


def test_given_separated_drums_then_their_hits_come_from_their_own_pass(monkeypatch):
    from transcriber.audio import pipeline

    told = []

    def muscriptor(audio, fast=False, labels=None, size="large", drums=False):
        told.append((float(audio[0, 0]), labels, drums))
        if drums:
            return {"drums": _rock_beat()}
        return {labels[0]: scale(count=pipeline.MIN_PART_NOTES)}

    def isolate(mix, label, size):
        level = {"violin": 0.5, "drums": 0.75}[label]
        return np.full((2, 44100), level, np.float32)

    monkeypatch.setattr(pipeline, "detect_timing", lambda mix: TIMING)
    monkeypatch.setattr(pipeline.instruments, "isolate_text", isolate)
    monkeypatch.setattr(pipeline.engines, "muscriptor_notes", muscriptor)

    result = pipeline.transcribe(
        np.ones((2, 44100), np.float32),
        pipeline.Options(separation="instruments", hints=("violin", "drums")),
        log=print,
    )

    assert told == [(0.5, ["violin"], False), (0.75, ["drums"], True)]
    assert set(result.parts) == {"violin", "drums"}
    assert len(result.parts["drums"]) == len(_rock_beat())


def test_given_drums_when_a_clean_up_step_runs_then_their_hits_are_kept(client, store):
    project = new_project(client, seconds=2.0)
    sheet = transcribe(client, project, clip_of(client, project)).json()
    job = store.load(sheet["id"])
    hits = [_hit(i * 0.125, HAT) for i in range(32)] + [_hit(3.0, CRASH)]
    job.parts = {"acoustic_piano": scale(count=16), "drums": hits}
    job.selection = list(job.parts)
    job.programs = {"acoustic_piano": 0, "drums": 0}
    store.save(job)

    for step in ("merge_restrikes", "remove_strays", "remove_doubled", "remove_quiet"):
        after = client.post(f"/jobs/{sheet['id']}/steps/{step}").json()
        drums = next(p for p in after["parts"] if p["id"] == "drums")
        assert drums["notes"] == len(hits), step
        assert drums["percussion"] is True


def test_given_a_job_transcribed_before_drums_when_they_are_written_then_a_new_version_has_them(
    store, pipeline
):
    heard = []
    svc = TranscriberService(
        store,
        transcribe=pipeline,
        detect_timing=lambda mix: TIMING,
        analyze=lambda mix, size: Analysis(list(DETECTED), dict(STYLES)),
        unload_when_idle=lambda: None,
        drum_hits=lambda audio, fast, size: heard.append(audio.shape) or _rock_beat(),
    )
    app.dependency_overrides[service] = lambda: svc
    try:
        client = TestClient(app)
        project = new_project(client, seconds=2.0)
        sheet = transcribe(
            client, project, clip_of(client, project),
            separation="instruments", instruments="acoustic_piano,electric_bass",
        ).json()
        assert "drums" not in {p["id"] for p in sheet["parts"]}

        after = client.post(f"/jobs/{sheet['id']}/drums").json()
    finally:
        app.dependency_overrides.clear()

    assert len(heard) == 1
    drums = next(p for p in after["parts"] if p["id"] == "drums")
    assert (drums["notes"], drums["included"], drums["percussion"]) == (len(_rock_beat()), True, True)
    assert drums["original"].endswith("drums.wav")
    assert after["history"]["versions"][-1]["step"] == "transcribe_drums"
    assert any(s["clef"] == "percussion" for s in after["score"]["staves"])


def test_given_the_instruments_to_choose_from_then_drums_are_offered_last(client):
    ids = [i["id"] for i in client.get("/instruments").json()]

    assert ids[-1] == "drums"
    assert "violin" in ids

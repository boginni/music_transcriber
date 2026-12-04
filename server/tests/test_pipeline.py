import numpy as np

from transcriber.audio.pipeline import find_doubles

from .conftest import TIMING, scale


def test_given_a_part_repeating_another_parts_notes_then_it_is_a_double():
    piano = scale(count=32)
    # "cello" cut out of a solo piano: the piano's own low notes, slightly late.
    cello = [dict(n, onset_time=n["onset_time"] + 0.02) for n in piano[:12]]

    assert find_doubles({"acoustic_piano": piano, "cello": cello}) == {"cello": "acoustic_piano"}


def test_given_a_bass_an_octave_under_the_piano_then_both_are_kept():
    piano = scale(low=48)
    bass = scale(low=36)  # same rhythm, real part an octave lower

    assert find_doubles({"acoustic_piano": piano, "electric_bass": bass}) == {}


def test_given_parts_sharing_a_few_notes_then_both_are_kept():
    voice = scale(low=60, count=20)
    flute = scale(low=60, count=5) + scale(start_s=0.25, low=72, count=15)

    assert find_doubles({"voice": voice, "flutes": flute}) == {}


def _doubled(monkeypatch):
    """The pipeline with its stages faked: a piano doubling a synth."""
    from transcriber.audio import pipeline

    def stage(mix, options, result, log):
        result.parts = {"synth_pad": scale(count=30), "acoustic_piano": scale(count=20)}

    monkeypatch.setattr(pipeline, "detect_timing", lambda mix: TIMING)
    monkeypatch.setattr(pipeline, "_by_instrument", stage)
    return pipeline


def test_given_detected_instruments_then_a_doubling_one_is_dropped(monkeypatch):
    pipeline = _doubled(monkeypatch)

    result = pipeline.transcribe(
        np.zeros((2, 44100), np.float32), pipeline.Options(separation="instruments"), log=print
    )

    assert list(result.parts) == ["synth_pad"]


def test_given_instruments_the_user_chose_then_doubling_ones_are_kept(monkeypatch):
    pipeline = _doubled(monkeypatch)

    result = pipeline.transcribe(
        np.zeros((2, 44100), np.float32),
        pipeline.Options(separation="instruments", hints=("synth_pad", "acoustic_piano")),
        log=print,
    )

    assert set(result.parts) == {"synth_pad", "acoustic_piano"}


def _analysis(styles: dict, *ids: tuple[str, float]):
    from transcriber.audio.instruments import Analysis, Detection

    return Analysis([Detection(i, share, 0.0, 0.0) for i, share in ids], styles)


def test_given_electronic_music_then_the_raw_mix_with_the_instruments_named():
    from transcriber.audio.instruments import recommend

    rec = recommend(_analysis(
        {"electronic": 1.0, "orchestral": 0.6},
        ("contrabass", 0.8), ("drums", 0.8), ("synth_lead", 0.6), ("synth_pad", 0.4),
    ))

    assert (rec.separation, rec.reason) == ("none", "electronic")
    assert rec.instruments == ["contrabass", "synth_lead", "synth_pad"]  # no drums


def test_given_one_instrument_then_the_raw_recording():
    from transcriber.audio.instruments import recommend

    rec = recommend(_analysis({"solo_piano": 0.95}, ("acoustic_piano", 0.95), ("cello", 0.3)))

    assert (rec.separation, rec.instruments, rec.reason) == ("none", ["acoustic_piano"], "solo")


def test_given_an_acoustic_ensemble_then_each_instrument_isolated():
    from transcriber.audio.instruments import recommend

    rec = recommend(_analysis(
        {"rock_pop": 0.7}, ("voice", 0.7), ("electric_bass", 0.6), ("drums", 0.9),
    ))

    assert rec.separation == "instruments"
    assert rec.instruments == ["voice", "electric_bass", "drums"]


def test_given_isolated_instruments_then_each_cut_is_told_every_chosen_one(monkeypatch):
    from transcriber.audio import pipeline

    told = {}

    def muscriptor(audio, fast=False, labels=None, size="large"):
        told[float(audio[0, 0])] = labels
        return {labels[0]: scale(count=pipeline.MIN_PART_NOTES)}

    monkeypatch.setattr(pipeline, "detect_timing", lambda mix: TIMING)
    sizes = set()

    def isolate(mix, label, size):
        sizes.add(size)
        return {
            "violin": np.full((2, 44100), 0.5, np.float32),
            "electric bass guitar": np.full((2, 44100), 0.25, np.float32),
        }.get(label, np.zeros((2, 44100), np.float32))

    monkeypatch.setattr(pipeline.instruments, "isolate_text", isolate)
    monkeypatch.setattr(pipeline.engines, "muscriptor_notes", muscriptor)

    result = pipeline.transcribe(
        np.ones((2, 44100), np.float32),
        pipeline.Options(
            separation="instruments", hints=("violin", "drums", "electric_bass"), isolator="base",
        ),
        log=print,
    )

    assert told == {0.5: ["violin", "electric_bass"], 0.25: ["electric_bass", "violin"]}
    assert set(result.parts) == {"violin", "electric_bass"}
    assert sizes == {"base"}


def test_given_labels_per_instrument_then_each_cut_is_told_only_itself_or_nothing(monkeypatch):
    from transcriber.audio import pipeline

    told = {}

    def muscriptor(audio, fast=False, labels=None, size="large"):
        told[float(audio[0, 0])] = labels
        # Whatever it's told, it calls half the notes guitar.
        notes = scale(count=2 * pipeline.MIN_PART_NOTES)
        return {"guitar": notes[::2], (labels or ["synth_lead"])[0]: notes[1::2]}

    monkeypatch.setattr(pipeline, "detect_timing", lambda mix: TIMING)
    monkeypatch.setattr(pipeline.instruments, "isolate_text", lambda mix, label, size: {
        "violin": np.full((2, 44100), 0.5, np.float32),
        "electric bass guitar": np.full((2, 44100), 0.25, np.float32),
    }[label])
    monkeypatch.setattr(pipeline.engines, "muscriptor_notes", muscriptor)

    result = pipeline.transcribe(
        np.ones((2, 44100), np.float32),
        pipeline.Options(
            separation="instruments", hints=("violin", "electric_bass"),
            labels=(("violin", "own"), ("electric_bass", "none")),
        ),
        log=print,
    )

    assert told == {0.5: ["violin"], 0.25: None}
    # Every note heard in a cut is that cut's instrument.
    assert len(result.parts["violin"]) == 2 * pipeline.MIN_PART_NOTES
    assert len(result.parts["electric_bass"]) == 2 * pipeline.MIN_PART_NOTES

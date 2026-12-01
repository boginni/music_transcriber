import numpy as np

from transcriber.audio import engines
from transcriber.audio.pipeline import Options, transcribe
from transcriber.audio.yourmt3 import label

from .conftest import TIMING


def test_given_a_broad_class_then_the_instrument_the_user_named_in_it():
    assert label(48) == "string_ensemble"
    assert label(48, ["violin"]) == "violin"
    assert label(24, ["distorted_electric_guitar"]) == "distorted_electric_guitar"
    assert label(100, ["voice", "synth_lead"]) == "voice"
    # Named instruments of other classes don't move it.
    assert label(48, ["contrabass", "synth_pad"]) == "string_ensemble"


class _Worker:
    def __init__(self, notes):
        self.notes = notes

    def transcribe(self, audio, on_progress):
        on_progress(1.0)
        return self.notes


def _note(program, pitch, onset, drum=False):
    return dict(drum=drum, program=program, pitch=pitch, onset=onset, offset=onset + 0.2)


def test_given_yourmt3_on_the_raw_recording_then_parts_by_named_label(monkeypatch):
    from transcriber.audio import pipeline

    notes = [_note(48, 60 + i % 12, i * 0.25) for i in range(16)]
    notes += [_note(0, 48 + i % 12, i * 0.25) for i in range(16)]
    notes += [_note(128, 36, i * 0.5, drum=True) for i in range(8)]
    monkeypatch.setattr(engines.models, "use", lambda *a, **k: 16.0)
    monkeypatch.setattr(engines.models, "yourmt3", lambda: _Worker(notes))
    monkeypatch.setattr(pipeline, "detect_timing", lambda mix: TIMING)

    result = transcribe(
        np.zeros((2, 44100 * 5), np.float32),
        Options(engine="yourmt3", separation="none", hints=("violin", "acoustic_piano")),
        log=lambda _: None,
    )

    assert {p: len(n) for p, n in result.parts.items()} == {"violin": 16, "acoustic_piano": 16}

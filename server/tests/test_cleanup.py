import numpy as np

from transcriber.audio.cleanup import Spectrum, doubled_notes, merge_restrikes
from transcriber.config import SR


def _tone(midi: int, seconds: float, strikes: list[float]) -> np.ndarray:
    """A pitch held for `seconds`, struck (loud, then decaying) at `strikes`."""
    t = np.arange(int(seconds * SR)) / SR
    env = np.full_like(t, 0.05)
    for s in strikes:
        after = t >= s
        env[after] = np.maximum(env[after], np.exp(-(t[after] - s) * 3))
    wave = env * np.sin(2 * np.pi * 440 * 2 ** ((midi - 69) / 12) * t)
    return np.stack([wave, wave]).astype(np.float32)


def _note(on, off, midi=69):
    return {"onset_time": on, "offset_time": off, "midi_note": midi}


def test_given_a_held_note_chopped_in_pieces_then_they_are_merged():
    spectrum = Spectrum(_tone(69, 3.0, strikes=[0.0]))  # one attack, held

    notes, merged = merge_restrikes([_note(0.0, 1.0), _note(1.0, 2.0), _note(2.0, 3.0)], spectrum)

    assert merged == 2
    assert notes == [_note(0.0, 3.0)]


def test_given_a_real_repeated_note_then_both_strikes_stay():
    spectrum = Spectrum(_tone(69, 2.0, strikes=[0.0, 1.0]))

    notes, merged = merge_restrikes([_note(0.0, 1.0), _note(1.0, 2.0)], spectrum)

    assert merged == 0
    assert len(notes) == 2


def test_given_a_gap_before_the_same_pitch_then_it_is_a_new_note():
    spectrum = Spectrum(_tone(69, 2.0, strikes=[0.0]))

    _, merged = merge_restrikes([_note(0.0, 0.8), _note(1.0, 2.0)], spectrum)

    assert merged == 0


def test_given_two_parts_playing_the_same_notes_then_the_smaller_leaves_them_out():
    big = [_note(i * 0.5, i * 0.5 + 0.4, 60 + i) for i in range(8)]
    small = [_note(0.02, 0.4, 60), _note(1.0, 1.4, 62), _note(3.0, 3.4, 40)]

    assert doubled_notes({"flutes": small, "violin": big}) == {"flutes": {0, 1}}

import numpy as np

from transcriber.audio.cleanup import Spectrum, doubled_notes, merge_restrikes, own_notes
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


def test_given_a_note_labelled_as_another_instrument_louder_in_its_cut_then_it_leaked():
    violin = Spectrum(0.1 * _tone(69, 2.0, strikes=[0.5]))  # the guitar, faint
    guitar = Spectrum(_tone(69, 2.0, strikes=[0.5]))
    heard = {"violin": [_note(0.0, 0.4, 76)], "guitar": [_note(0.5, 1.0)]}

    notes, dropped = own_notes("violin", heard, {"violin": violin, "guitar": guitar}.get)

    assert dropped == 1
    assert notes == [_note(0.0, 0.4, 76)]


def test_given_a_note_labelled_as_another_instrument_louder_in_this_cut_then_it_is_kept():
    violin = Spectrum(_tone(69, 2.0, strikes=[0.5]))
    guitar = Spectrum(0.1 * _tone(69, 2.0, strikes=[0.5]))  # the violin leaking
    heard = {"violin": [], "guitar": [_note(0.5, 1.0)]}

    notes, dropped = own_notes("violin", heard, {"violin": violin, "guitar": guitar}.get)

    assert dropped == 0
    assert notes == [_note(0.5, 1.0)]


def test_given_a_label_without_a_cut_then_its_notes_are_kept():
    violin = Spectrum(_tone(69, 2.0, strikes=[0.5]))

    notes, dropped = own_notes("violin", {"organ": [_note(0.5, 1.0)]}, {"violin": violin}.get)

    assert (notes, dropped) == ([_note(0.5, 1.0)], 0)

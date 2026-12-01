from transcriber.audio.pipeline import find_doubles

from .conftest import scale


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

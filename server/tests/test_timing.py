import numpy as np

from transcriber.audio.timing import _dominant_bpm


def test_given_a_tracker_that_switches_pulse_for_a_section_then_the_dominant_tempo_wins():
    # 143 BPM, with a stretch where the tracker locks onto 1.5x the pulse.
    steady = np.arange(0, 60, 60 / 143)
    fast = steady[-1] + np.arange(1, 40) * 60 / 214.5
    beats = np.concatenate([steady, fast, fast[-1] + np.arange(1, 60) * 60 / 143])

    bpm, agree = _dominant_bpm(beats)

    assert abs(bpm - 143) < 0.5
    assert 0.6 < agree < 0.9

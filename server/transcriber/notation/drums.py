"""Drum hits -> a percussion staff.

Each General MIDI percussion key gets a line or space on a five-line staff
(the common drum-set layout: kick in the bottom space, snare on the third
space, cymbals above the staff with x heads). The notes are written at those
display pitches; what plays is the original key, kept beside them.
"""

from music21 import chord, clef, instrument, key, meter, note, stream

from ..audio.engines import NoteEvent
from ..audio.timing import Timing

GRID = 4
# The note values a hit is written with: the longest that fits before the
# next hit (or the bar line), so a groove reads as eighths, not 16ths + rests.
_VALUES = (1.0, 0.75, 0.5, 0.25)

# GM key -> (display step and octave, x head)
_KICK, _SNARE, _HAT, _RIDE, _CRASH = ("F", 4), ("C", 5), ("G", 5), ("F", 5), ("A", 5)
_POSITIONS: dict[int, tuple[tuple[str, int], bool]] = {
    35: (_KICK, False),
    36: (_KICK, False),
    37: (_SNARE, True),  # side stick
    38: (_SNARE, False),
    39: (_SNARE, True),  # hand clap
    40: (_SNARE, False),
    41: (("A", 4), False),  # floor toms
    43: (("A", 4), False),
    42: (_HAT, True),
    44: (("D", 4), True),  # hi-hat pedal
    45: (("D", 5), False),  # low / mid toms
    47: (("D", 5), False),
    46: (_HAT, True),
    48: (("E", 5), False),  # high toms
    50: (("E", 5), False),
    49: (_CRASH, True),
    52: (_CRASH, True),
    55: (_CRASH, True),
    57: (_CRASH, True),
    51: (_RIDE, True),
    53: (_RIDE, True),
    59: (_RIDE, True),
}
_OTHER = (("E", 5), True)  # tambourine, cowbell, latin percussion...


def display(key_number: int) -> tuple[str, int, bool]:
    (step, octave), x = _POSITIONS.get(key_number, _OTHER)
    return step, octave, x


def _quarters(seconds: float, timing: Timing) -> float:
    return round((seconds + timing.lead) * timing.bpm / 60.0 * GRID) / GRID


def hit_events(events: list[NoteEvent], timing: Timing) -> list[list[float]]:
    """What the drums play, on the same grid as the written parts: each hit
    lasts a moment, the kit sample rings out on its own."""
    to_s = lambda q: round(q * 60.0 / timing.bpm - timing.lead, 4)  # noqa: E731
    hits = sorted({(_quarters(e["onset_time"], timing), e["midi_note"]) for e in events})
    return [[max(0.0, to_s(q)), to_s(q) + 0.2, k] for q, k in hits if to_s(q) + 0.2 > 0]


def build_drum_staff(events: list[NoteEvent], timing: Timing, name: str, abbrev: str) -> stream.Part:
    bar = timing.beats_per_bar
    onsets: dict[float, set[int]] = {}
    for e in events:
        onsets.setdefault(_quarters(e["onset_time"], timing), set()).add(e["midi_note"])
    starts = sorted(s for s in onsets if s >= 0)

    staff = stream.Part()
    for i, start in enumerate(starts):
        nxt = starts[i + 1] if i + 1 < len(starts) else start + 1
        room = min(nxt - start, (start // bar + 1) * bar - start)
        dur = next((v for v in _VALUES if v <= room + 1e-9), 1 / GRID)
        heads = {}
        for k in sorted(onsets[start]):
            step, octave, x = display(k)
            heads.setdefault(f"{step}{octave}", x)
        notes = []
        for p, x in heads.items():
            n = note.Note(p)
            if x:
                n.notehead = "x"
            notes.append(n)
        el = chord.Chord(notes)
        el.quarterLength = dur
        staff.insert(start, el)

    inst = instrument.Instrument()
    inst.partName = staff.partName = name
    inst.partAbbreviation = staff.partAbbreviation = abbrev
    inst.midiChannel = 9
    staff.insert(0, inst)
    staff.insert(0, clef.PercussionClef())
    staff.insert(0, key.KeySignature(0))
    staff.insert(0, meter.TimeSignature(f"{bar}/4"))
    return staff

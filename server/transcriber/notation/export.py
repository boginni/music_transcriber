"""Score -> plain JSON that the app engraves and plays itself.

The server only decides *what* is written (measures, notes, rests, ties,
accidentals, clefs); the app draws it with widgets and synthesizes the sound,
so changing an instrument or the zoom costs no server round trip.

Staff JSON:
  {"name", "abbrev", "clef": "treble" | "bass" | "bass8vb" | "percussion",
   "measures": [[element, ...], ...]}          one list per bar, in order

Element (offsets/durations in quarter notes, offset from the start of its bar):
  {"o": 1.5, "d": 0.5, "type": "eighth", "dots": 0, "rest": false,
   "notes": [[step, octave, alter, accidental, tie, head], ...]}
  step 0..6 = C..B, alter -2..2, accidental = sign to draw ("" | "#" | "b" |
  "n" | "##" | "bb"), tie = "" | "start" | "stop" | "continue", head = "" |
  "x" (percussion: a cymbal). On a percussion staff the step and octave are
  only a position; the play events carry the drum keys.

Play events per part, at sounding pitch and in recording time:
  [[start_s, end_s, midi], ...]
"""

import copy
from pathlib import Path

import mido
from music21 import chord, clef, note, stream

from ..audio.timing import Timing

_STEPS = "CDEFGAB"
_ACCIDENTALS = {
    "sharp": "#",
    "flat": "b",
    "natural": "n",
    "double-sharp": "##",
    "double-flat": "bb",
}


def _clef_name(staff: stream.Part) -> str:
    c = staff.recurse().getElementsByClass(clef.Clef).first()
    if isinstance(c, clef.PercussionClef):
        return "percussion"
    if isinstance(c, clef.Bass8vbClef):
        return "bass8vb"
    return "bass" if isinstance(c, clef.FClef) else "treble"


def _notated(staff: stream.Part) -> stream.Part:
    """Bars, rests, ties across bar lines and accidentals (in the key), with
    every duration a single drawable note value."""
    s = stream.Part()
    for el in staff.flatten().notes:
        if not el.pitches:  # chordify writes silence as empty chords
            continue
        if len(el.pitches) == 1:
            n = copy.deepcopy(el.notes[0])
            n.tie = el.notes[0].tie or el.tie
        else:
            n = copy.deepcopy(el)
        n.quarterLength = el.quarterLength
        s.insert(el.offset, n)
    for cls in ("Clef", "KeySignature", "TimeSignature"):
        for x in staff.flatten().getElementsByClass(cls):
            s.insert(0, copy.deepcopy(x))
    out = s.makeNotation()
    out.makeRests(fillGaps=True, inPlace=True, timeRangeFromBarDuration=True)
    out.splitAtDurations(recurse=True)
    return out


def _note_json(n: note.Note, chord_tie) -> list:
    p = n.pitch
    acc = p.accidental
    shown = _ACCIDENTALS.get(acc.name, "") if acc is not None and acc.displayStatus else ""
    tie = n.tie or chord_tie
    return [
        _STEPS.index(p.step),
        p.octave,
        int(p.alter),
        shown,
        tie.type if tie is not None else "",
        "x" if n.notehead == "x" else "",
    ]


def _element_json(el) -> dict:
    out = {
        "o": float(el.offset),
        "d": float(el.quarterLength),
        "type": el.duration.type,
        "dots": el.duration.dots,
        "rest": el.isRest,
    }
    if isinstance(el, chord.Chord):
        out["notes"] = [_note_json(n, el.tie) for n in sorted(el.notes, key=lambda n: n.pitch.ps)]
    elif isinstance(el, note.Note):
        out["notes"] = [_note_json(el, None)]
    else:
        out["notes"] = []
    return out


def _play_events(
    measures: list[stream.Measure], beats_per_bar: int, transpose: int, timing: Timing
) -> list[list[float]]:
    """What the staff sounds like: tied notes merged into one held note."""
    to_s = lambda q: round(q * 60.0 / timing.bpm - timing.lead, 4)  # noqa: E731
    done: list[list[float]] = []
    held: dict[int, list[float]] = {}  # midi -> [start_q, end_q]
    for i, m in enumerate(measures):
        bar = i * beats_per_bar
        for el in m.notes:
            start = bar + float(el.offset)
            end = start + float(el.quarterLength)
            notes = el.notes if isinstance(el, chord.Chord) else [el]
            for n in notes:
                midi = int(n.pitch.midi) - transpose
                tie = (n.tie or el.tie)
                kind = tie.type if tie is not None else ""
                if kind in ("stop", "continue") and midi in held:
                    held[midi][1] = end
                else:
                    if midi in held:
                        done.append([*held.pop(midi), midi])
                    held[midi] = [start, end]
                if kind not in ("start", "continue"):
                    done.append([*held.pop(midi), midi])
    done += [[*v, midi] for midi, v in held.items()]
    done.sort()
    return [[max(0.0, to_s(s)), to_s(e), midi] for s, e, midi in done if to_s(e) > 0]


def score_json(
    staves: dict[str, list[stream.Part]],
    timing: Timing,
    sharps: int,
    transposes: dict[str, int],
    hits: dict[str, list[list[float]]] | None = None,
) -> tuple[dict, dict[str, list[list[float]]]]:
    """(score for the app to draw, play events per part). `hits`: play
    events of percussion parts, whose written pitches are only positions."""
    out_staves, groups, play = [], [], {}
    notated = {
        part: [(staff, list(_notated(staff).getElementsByClass(stream.Measure))) for staff in parts]
        for part, parts in staves.items()
    }
    bars = max((len(ms) for parts in notated.values() for _, ms in parts), default=0)
    for part, parts in notated.items():
        indexes = []
        events: list[list[float]] = []
        for staff, measures in parts:
            indexes.append(len(out_staves))
            out_staves.append(
                {
                    "part": part,
                    "name": staff.partName,
                    "abbrev": staff.partAbbreviation,
                    "clef": _clef_name(staff),
                    "measures": [[_element_json(el) for el in m.notesAndRests] for m in measures]
                    + [[] for _ in range(bars - len(measures))],  # empty bar = whole rest
                }
            )
            events += _play_events(measures, timing.beats_per_bar, transposes.get(part, 0), timing)
        groups.append({"part": part, "staves": indexes})
        play[part] = (hits or {}).get(part) or sorted(events)
    score = {
        "sharps": sharps,  # key signature: > 0 sharps, < 0 flats
        "beatsPerBar": timing.beats_per_bar,
        "bars": bars,
        "staves": out_staves,
        "groups": groups,  # grand staves (piano RH + LH) share a brace
    }
    return score, play


def write_midi(
    play: dict[str, list[list[float]]],
    programs: dict[str, int],
    path: Path,
    percussion: frozenset[str] = frozenset(),
) -> None:
    """The play events as a MIDI file (one track per part, drums on the GM
    percussion channel), for exporting."""
    ticks_per_s = 960  # at mido's default 120 BPM, 480 ticks per beat
    mid = mido.MidiFile(ticks_per_beat=480)
    pitched = (ch if ch < 9 else ch + 1 for ch in range(15))
    for part, events in play.items():
        channel = 9 if part in percussion else next(pitched, None)
        if channel is None:
            continue
        msgs = [(0, mido.Message("program_change", channel=channel, program=programs.get(part, 0)))]
        for start, end, midi in events:
            msgs.append((round(start * ticks_per_s), mido.Message("note_on", channel=channel, note=midi, velocity=80)))
            msgs.append((round(end * ticks_per_s), mido.Message("note_off", channel=channel, note=midi)))
        msgs.sort(key=lambda m: (m[0], m[1].type == "note_on"))  # offs before ons
        track = mido.MidiTrack([mido.MetaMessage("track_name", name=part, time=0)])
        now = 0
        for at, msg in msgs:
            track.append(msg.copy(time=at - now))
            now = at
        mid.tracks.append(track)
    mid.save(path)

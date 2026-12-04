"""Note events -> a readable multi-staff score (music21)."""

import numpy as np
from music21 import (
    analysis,
    chord,
    clef,
    instrument,
    key,
    layout,
    metadata,
    meter,
    note,
    pitch,
    stream,
)

from ..audio.engines import NoteEvent
from ..audio.timing import Timing
from .drums import build_drum_staff
from .parts import PRESETS, Catalogue, PartSpec

GRID = 4  # quantize to 16th notes (4 per quarter)
SPLIT_PITCH = 60  # grand staff: middle C and up goes to the right hand

# "Simplify" mode: aim for something a human can read/play.
MIN_NOTE_SEC = 0.06  # shorter detections are mostly artifacts
ONSET_CLUSTER_SEC = 0.05  # notes starting this close count as "together"
MERGE_GAP_SEC = 0.12  # single lines: same pitch re-struck this soon = one held note


# ------------------------------------------------------------- note cleanup


def _cluster_by_onset(events: list[NoteEvent]) -> list[list[NoteEvent]]:
    clusters: list[list[NoteEvent]] = []
    for ev in sorted(events, key=lambda e: e["onset_time"]):
        if clusters and ev["onset_time"] - clusters[-1][0]["onset_time"] < ONSET_CLUSTER_SEC:
            clusters[-1].append(ev)
        else:
            clusters.append([ev])
    return clusters


def _monophonic(events: list[NoteEvent], keep: str) -> list[NoteEvent]:
    """Reduce to a single line: the top note (melody) or bottom note (bass) of
    each onset, each note cut off where the next one starts."""
    pick = max if keep == "top" else min
    line = [dict(pick(c, key=lambda e: e["midi_note"])) for c in _cluster_by_onset(events)]
    for cur, nxt in zip(line, line[1:], strict=False):
        cur["offset_time"] = min(cur["offset_time"], nxt["onset_time"])
    line = [e for e in line if e["offset_time"] - e["onset_time"] >= MIN_NOTE_SEC / 2]

    # A sustained sung/bass note often gets re-detected as many short repeats
    # (vibrato, syllables); fold those back into one held note.
    merged: list[NoteEvent] = []
    for ev in line:
        prev = merged[-1] if merged else None
        if (
            prev
            and prev["midi_note"] == ev["midi_note"]
            and ev["onset_time"] - prev["offset_time"] < MERGE_GAP_SEC
        ):
            prev["offset_time"] = ev["offset_time"]
        else:
            merged.append(ev)
    return merged


def clean(events: list[NoteEvent], spec: PartSpec, simplify: bool) -> list[NoteEvent]:
    if spec.percussion:
        return events
    events = [e for e in events if spec.min_pitch <= e["midi_note"] <= spec.max_pitch]
    if simplify:
        events = [e for e in events if e["offset_time"] - e["onset_time"] >= MIN_NOTE_SEC]
    if spec.mono:
        events = _monophonic(events, spec.mono)
    return events


# ------------------------------------------------------------------- score


def _spell(midi: int, flats: bool) -> pitch.Pitch:
    p = pitch.Pitch(midi=midi)
    if flats and p.accidental is not None and p.accidental.name == "sharp":
        p = p.getEnharmonic()
    return p


def _build_staff(
    events: list[NoteEvent],
    timing: Timing,
    k: key.Key,
    *,
    name: str,
    abbrev: str,
    program: int,
    staff_clef: clef.Clef,
    max_notes: int | None,
    keep_top: bool,
    transpose: int = 0,
) -> stream.Part:
    bps = timing.bpm / 60.0
    q = lambda s: round((s + timing.lead) * bps * GRID) / GRID  # noqa: E731
    flats = k.sharps < 0
    part = stream.Part()

    # Group notes that start on the same grid position into chords.
    groups: dict[float, list] = {}
    for ev in events:
        start = q(ev["onset_time"])
        dur = max(1 / GRID, q(ev["offset_time"]) - start)
        groups.setdefault(start, []).append((ev["midi_note"], dur))

    for start, items in sorted(groups.items()):
        dur = max(d for _, d in items)
        pitches = sorted({p for p, _ in items})
        if max_notes:
            pitches = pitches[-max_notes:] if keep_top else pitches[:max_notes]
        spelled = [_spell(p + transpose, flats) for p in pitches]
        el = note.Note(spelled[0]) if len(spelled) == 1 else chord.Chord(spelled)
        el.quarterLength = dur
        part.insert(start, el)

    # chordify resolves overlapping notes into a single readable voice.
    staff = part.chordify()
    inst = instrument.Instrument()
    inst.partName = staff.partName = name
    inst.partAbbreviation = staff.partAbbreviation = abbrev
    inst.midiProgram = program
    staff.insert(0, inst)
    staff.insert(0, staff_clef)
    staff.insert(0, key.KeySignature(k.sharps))
    staff.insert(0, meter.TimeSignature(f"{timing.beats_per_bar}/4"))
    return staff


def _auto_clef(events: list[NoteEvent]) -> clef.Clef:
    """Treble or bass, whichever fits where this instrument actually plays."""
    median = float(np.median([e["midi_note"] for e in events]))
    return clef.TrebleClef() if median >= 57 else clef.BassClef()


def _detect_key(events: list[NoteEvent]) -> key.Key:
    """Krumhansl key-finding over all detected pitches, weighted by duration."""
    s = stream.Stream()
    for ev in events:
        n = note.Note(ev["midi_note"])
        dur = float(ev["offset_time"] - ev["onset_time"])
        n.quarterLength = max(0.25, round(dur * 4) / 4)
        s.append(n)
    return analysis.discrete.KrumhanslSchmuckler().getSolution(s)


def build_score(
    part_events: dict[str, list[NoteEvent]],
    timing: Timing,
    title: str,
    simplify: bool,
    catalogue: Catalogue = PRESETS,
) -> tuple[stream.Score, key.Key, dict[str, list[stream.Part]]]:
    """Returns the score, its key, and which staves belong to each part."""
    cleaned = {
        p: evs
        for p in catalogue.order(part_events)
        if (evs := clean(part_events[p], catalogue.spec(p), simplify))
    }
    k = _detect_key(
        [e for p, evs in cleaned.items() if not catalogue.spec(p).percussion for e in evs]
        or [e for evs in cleaned.values() for e in evs]
    )

    score = stream.Score()
    score.metadata = metadata.Metadata(title=title, composer="")
    staves: dict[str, list[stream.Part]] = {}

    for part, events in cleaned.items():
        spec = catalogue.spec(part)
        max_notes = spec.max_notes if simplify and not spec.mono else None
        common = dict(timing=timing, k=k, program=spec.program)
        if spec.percussion:
            staff = build_drum_staff(events, timing, spec.name, spec.abbrev)
            score.insert(0, staff)
            staves[part] = [staff]
        elif spec.grand_staff:
            rh = _build_staff(
                [e for e in events if e["midi_note"] >= SPLIT_PITCH], **common,
                name=f"{spec.name} RH", abbrev=f"{spec.abbrev} RH",
                staff_clef=clef.TrebleClef(), max_notes=max_notes, keep_top=True,
            )
            lh = _build_staff(
                [e for e in events if e["midi_note"] < SPLIT_PITCH], **common,
                name=f"{spec.name} LH", abbrev=f"{spec.abbrev} LH",
                staff_clef=clef.BassClef(),
                max_notes=2 if simplify else None, keep_top=False,
            )
            score.insert(0, rh)
            score.insert(0, lh)
            score.insert(0, layout.StaffGroup([rh, lh], symbol="brace"))
            staves[part] = [rh, lh]
        else:
            staff = _build_staff(
                events, **common,
                name=spec.name, abbrev=spec.abbrev,
                staff_clef=clef.Bass8vbClef() if spec.written_octave_up else _auto_clef(events),
                max_notes=max_notes, keep_top=True,
                transpose=12 if spec.written_octave_up else 0,
            )
            score.insert(0, staff)
            staves[part] = [staff]
    return score, k, staves

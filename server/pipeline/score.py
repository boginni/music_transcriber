"""Note events -> a readable multi-staff score (music21).

A "part" is either a Demucs stem ("vocals", "piano", ...) or a MuScriptor
instrument label ("acoustic_piano", "flutes", ...). Each gets a PartSpec that
says how to notate it: one line or chords, which clef, which octave.
"""

from dataclasses import dataclass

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

from .engines import Timing

GRID = 4  # quantize to 16th notes (4 per quarter)
SPLIT_PITCH = 60  # grand staff: middle C and up goes to the right hand

# "Simplify" mode: aim for something a human can read/play.
MIN_NOTE_SEC = 0.06  # shorter detections are mostly artifacts
ONSET_CLUSTER_SEC = 0.05  # notes starting this close count as "together"
MERGE_GAP_SEC = 0.12  # single lines: same pitch re-struck this soon = one held note

MIN_PART_NOTES = 12  # fewer than this is noise, not a part


@dataclass(frozen=True)
class PartSpec:
    name: str
    abbrev: str
    program: int  # default General MIDI instrument for playback
    # "top": keep only the highest note (melody); "bottom": lowest (bass line);
    # None: keep chords (thinned to max_notes when simplifying).
    mono: str | None = None
    max_notes: int = 3
    # Only for separated stems: notes outside this range are mostly other
    # instruments leaking into the stem.
    min_pitch: int = 0
    max_pitch: int = 127
    grand_staff: bool = False
    # Basses are conventionally written an octave above how they sound.
    written_octave_up: bool = False


# Demucs stems, in score order.
STEM_SPECS: dict[str, PartSpec] = {
    "vocals": PartSpec(
        "Vocals (melody)", "Voc.", 73, mono="top", min_pitch=45,
        max_pitch=84,  # C6: above that it's vocal chops/effects, not singing
    ),
    "other": PartSpec("Synth / Other", "Syn.", 81, min_pitch=48),
    "guitar": PartSpec("Guitar", "Gtr.", 27, min_pitch=40),
    "piano": PartSpec("Piano", "Pno.", 0, grand_staff=True),
    "bass": PartSpec(
        "Bass", "Bass", 38, mono="bottom",
        max_pitch=55,  # G3: higher detections are overtones / kick bleed
        written_octave_up=True,
    ),
}


def _mono(name, abbrev, program, **kw):
    return PartSpec(name, abbrev, program, mono="top", **kw)


def _bass(name, abbrev, program):
    return PartSpec(name, abbrev, program, mono="bottom", written_octave_up=True)


# MuScriptor instrument labels, in (roughly orchestral) score order.
INSTRUMENT_SPECS: dict[str, PartSpec] = {
    "voice": _mono("Voice (melody)", "Voc.", 73),
    "flutes": _mono("Flute", "Fl.", 73),
    "oboe": _mono("Oboe", "Ob.", 68),
    "english_horn": _mono("English Horn", "E.H.", 69),
    "clarinet": _mono("Clarinet", "Cl.", 71),
    "bassoon": _mono("Bassoon", "Bsn.", 70),
    "soprano_and_alto_sax": _mono("Alto Sax", "A.Sx.", 65),
    "tenor_sax": _mono("Tenor Sax", "T.Sx.", 66),
    "baritone_sax": _mono("Baritone Sax", "B.Sx.", 67),
    "french_horn": _mono("Horn", "Hn.", 60),
    "trumpet": _mono("Trumpet", "Tpt.", 56),
    "trombone": _mono("Trombone", "Tbn.", 57),
    "tuba": _mono("Tuba", "Tba.", 58),
    "brass_section": PartSpec("Brass", "Brass", 61),
    "synth_lead": _mono("Synth Lead", "Lead", 81),
    "synth_pad": PartSpec("Synth Pad", "Pad", 89),
    "orchestra_hit": PartSpec("Orchestra Hit", "Hit", 55),
    "chromatic_percussion": PartSpec("Mallets / Bells", "Mal.", 9),
    "timpani": PartSpec("Timpani", "Timp.", 47, mono="bottom"),
    "acoustic_guitar": PartSpec("Acoustic Guitar", "A.Gtr.", 25),
    "clean_electric_guitar": PartSpec("Electric Guitar", "E.Gtr.", 27),
    "distorted_electric_guitar": PartSpec("Distorted Guitar", "D.Gtr.", 30),
    "acoustic_piano": PartSpec("Piano", "Pno.", 0, grand_staff=True),
    "electric_piano": PartSpec("Electric Piano", "E.Pno.", 4, grand_staff=True),
    "organ": PartSpec("Organ", "Org.", 19, grand_staff=True),
    "orchestral_harp": PartSpec("Harp", "Hp.", 46, grand_staff=True),
    "violin": _mono("Violin", "Vln.", 40),
    "viola": _mono("Viola", "Vla.", 41),
    "cello": _mono("Cello", "Vc.", 42),
    "string_ensemble": PartSpec("Strings", "Str.", 48),
    "synth_strings": PartSpec("Synth Strings", "S.Str.", 50),
    "contrabass": _bass("Contrabass", "Cb.", 43),
    "acoustic_bass": _bass("Acoustic Bass", "A.Bass", 32),
    "electric_bass": _bass("Bass", "Bass", 33),
}

_ORDER = list(STEM_SPECS) + list(INSTRUMENT_SPECS)


def spec_for(part: str) -> PartSpec:
    if part in STEM_SPECS:
        return STEM_SPECS[part]
    if part in INSTRUMENT_SPECS:
        return INSTRUMENT_SPECS[part]
    return PartSpec(part.replace("_", " ").title(), part[:4] + ".", 0)


def score_order(parts) -> list[str]:
    return sorted(parts, key=lambda p: _ORDER.index(p) if p in _ORDER else len(_ORDER))


# ------------------------------------------------------------- note cleanup


def _cluster_by_onset(events: list[dict]) -> list[list[dict]]:
    clusters: list[list[dict]] = []
    for ev in sorted(events, key=lambda e: e["onset_time"]):
        if clusters and ev["onset_time"] - clusters[-1][0]["onset_time"] < ONSET_CLUSTER_SEC:
            clusters[-1].append(ev)
        else:
            clusters.append([ev])
    return clusters


def _monophonic(events: list[dict], keep: str) -> list[dict]:
    """Reduce to a single line: the top note (melody) or bottom note (bass) of
    each onset, each note cut off where the next one starts."""
    pick = max if keep == "top" else min
    line = [dict(pick(c, key=lambda e: e["midi_note"])) for c in _cluster_by_onset(events)]
    for cur, nxt in zip(line, line[1:]):
        cur["offset_time"] = min(cur["offset_time"], nxt["onset_time"])
    line = [e for e in line if e["offset_time"] - e["onset_time"] >= MIN_NOTE_SEC / 2]

    # A sustained sung/bass note often gets re-detected as many short repeats
    # (vibrato, syllables); fold those back into one held note.
    merged: list[dict] = []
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


def clean(events: list[dict], spec: PartSpec, simplify: bool) -> list[dict]:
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
    events: list[dict],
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


def _auto_clef(events: list[dict]) -> clef.Clef:
    """Treble or bass, whichever fits where this instrument actually plays."""
    median = float(np.median([e["midi_note"] for e in events]))
    return clef.TrebleClef() if median >= 57 else clef.BassClef()


def _detect_key(events: list[dict]) -> key.Key:
    """Krumhansl key-finding over all detected pitches, weighted by duration."""
    s = stream.Stream()
    for ev in events:
        n = note.Note(ev["midi_note"])
        dur = float(ev["offset_time"] - ev["onset_time"])
        n.quarterLength = max(0.25, round(dur * 4) / 4)
        s.append(n)
    return analysis.discrete.KrumhanslSchmuckler().getSolution(s)


def build_score(
    part_events: dict[str, list[dict]],
    timing: Timing,
    title: str,
    simplify: bool,
) -> tuple[stream.Score, key.Key, dict[str, list[stream.Part]]]:
    """Returns the score, its key, and which staves belong to each part."""
    cleaned = {
        p: evs
        for p in score_order(part_events)
        if (evs := clean(part_events[p], spec_for(p), simplify))
    }
    k = _detect_key([e for evs in cleaned.values() for e in evs])

    score = stream.Score()
    score.metadata = metadata.Metadata(title=title, composer="")
    staves: dict[str, list[stream.Part]] = {}

    for part, events in cleaned.items():
        spec = spec_for(part)
        max_notes = spec.max_notes if simplify and not spec.mono else None
        common = dict(timing=timing, k=k, program=spec.program)
        if spec.grand_staff:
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

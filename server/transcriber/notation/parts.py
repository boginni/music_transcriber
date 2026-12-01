"""What each part is called and how it is notated.

A part is a Demucs stem ("vocals", "piano", ...) or a MuScriptor instrument
label ("acoustic_piano", "flutes", ...). Each gets a PartSpec that says how to
notate it: one line or chords, which clef, which octave.
"""

from dataclasses import dataclass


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

"""Score -> audio, so the app can play the transcription back: each part's
staves become a MIDI file and are rendered through a General MIDI SoundFont
with FluidSynth."""

import copy
import os
import subprocess
from pathlib import Path

import mido
import soundfile as sf
from music21 import stream, tempo

from .engines import SR, Timing

SOUNDFONT = os.environ.get("SOUNDFONT", "/usr/share/sounds/sf2/FluidR3_GM.sf2")

# General MIDI programs offered in the app's instrument picker.
GM_CHOICES = {
    0: "Grand Piano",
    4: "Electric Piano",
    9: "Glockenspiel",
    19: "Church Organ",
    16: "Organ",
    24: "Nylon Guitar",
    25: "Steel Guitar",
    27: "Clean Electric Guitar",
    30: "Distortion Guitar",
    32: "Acoustic Bass",
    33: "Electric Bass",
    38: "Synth Bass",
    40: "Violin",
    41: "Viola",
    42: "Cello",
    43: "Contrabass",
    46: "Harp",
    47: "Timpani",
    48: "Strings",
    50: "Synth Strings",
    52: "Choir",
    55: "Orchestra Hit",
    56: "Trumpet",
    57: "Trombone",
    58: "Tuba",
    60: "French Horn",
    61: "Brass Section",
    65: "Alto Sax",
    66: "Tenor Sax",
    67: "Baritone Sax",
    68: "Oboe",
    69: "English Horn",
    70: "Bassoon",
    71: "Clarinet",
    73: "Flute",
    80: "Square Lead",
    81: "Saw Lead",
    89: "Warm Pad",
}


def write_midi(parts: list[stream.Part], timing: Timing, transpose: int, path: Path):
    """MIDI that sounds like the sheet: same quantized notes, at the song's
    tempo (the sheet hides the tempo mark), at sounding pitch."""
    s = stream.Score()
    for part in parts:
        c = copy.deepcopy(part)
        if transpose:
            c.transpose(transpose, inPlace=True)
        c.insert(0, tempo.MetronomeMark(number=timing.bpm))
        s.insert(0, c)
    s.write("midi", fp=str(path))


def render_synth(job_dir: Path, part: str, program: int, timing: Timing) -> None:
    """play_<part>.mid -> synth_<part>.wav using the given GM instrument,
    lined up with the original recording."""
    mid = mido.MidiFile(job_dir / f"play_{part}.mid")
    for track in mid.tracks:
        channels = {m.channel for m in track if hasattr(m, "channel")}
        msgs, carry = [], 0
        for m in track:  # drop music21's program changes, keep timing intact
            if m.type == "program_change":
                carry += m.time
                continue
            msgs.append(m.copy(time=m.time + carry))
            carry = 0
        track[:] = [
            mido.Message("program_change", channel=c, program=program, time=0)
            for c in sorted(channels)
        ] + msgs
    synth_mid = job_dir / f"synth_{part}.mid"
    mid.save(synth_mid)
    wav_path = job_dir / f"synth_{part}.wav"
    subprocess.run(
        [
            "fluidsynth", "-ni", "-q", "-g", "0.7", "-r", str(SR),
            "-F", str(wav_path), SOUNDFONT, str(synth_mid),
        ],
        check=True,
        capture_output=True,
    )
    # The score starts `lead` seconds before the recording does (so its bar
    # lines sit on the downbeats); cut that off to line the audio back up.
    skip = round(timing.lead * SR)
    if skip:
        audio, sr = sf.read(wav_path, dtype="int16")
        sf.write(wav_path, audio[skip:], sr, subtype="PCM_16")

"""Proof-of-concept local transcription server.

MP3 -> (Demucs htdemucs_6s, GPU) one audio stem per instrument
    -> (ByteDance piano transcription model, GPU) note events for each stem
    -> (music21) one staff per instrument: vocals/bass reduced to a single line,
       optional "simplify", detected key signature -> MusicXML + MIDI
    -> (verovio + cairosvg) PNG pages
    -> (FluidSynth + General MIDI SoundFont) one synthesized audio track per
       instrument, so the app can play the transcription back

Run:  uv run uvicorn server:app --port 8765
"""

import copy
import json
import os
import re
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
import time
import urllib.request
import uuid
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from pathlib import Path
from typing import Callable

import cairosvg
import librosa
import mido
import numpy as np
import soundfile as sf
import torch
import verovio
from demucs.apply import apply_model
from demucs.pretrained import get_model
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.staticfiles import StaticFiles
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
    tempo,
)
import piano_transcription_inference.inference as _pti
from piano_transcription_inference import PianoTranscription, sample_rate

ROOT = Path(__file__).parent
OUTPUT = ROOT / "output"
OUTPUT.mkdir(exist_ok=True)

CHECKPOINT = ROOT / "models" / "note_F1=0.9677_pedal_F1=0.9186.pth"
CHECKPOINT_URL = (
    "https://zenodo.org/record/4034264/files/"
    "CRNN_note_F1%3D0.9677_pedal_F1%3D0.9186.pth?download=1"
)

GRID = 4  # quantize to 16th notes (4 per quarter)
SPLIT_PITCH = 60  # piano: middle C and up goes to the right hand

# "Simplify" mode: aim for something a human can read/play.
MIN_NOTE_SEC = 0.06  # shorter detections are mostly artifacts
ONSET_CLUSTER_SEC = 0.05  # notes starting this close count as "together"
MERGE_GAP_SEC = 0.12  # single lines: same pitch re-struck this soon = one held note

# A stem is left out of the score when it's basically silence/bleed.
MIN_STEM_RMS_RATIO = 0.06  # stem loudness relative to the full mix
MIN_STEM_NOTES = 12


@dataclass(frozen=True)
class StemSpec:
    """How one Demucs stem becomes staves in the score."""

    name: str
    abbrev: str
    make_instrument: Callable[[], instrument.Instrument]
    # "top": keep only the highest note (melody); "bottom": lowest (bass line);
    # None: keep chords (thinned to max_notes when simplifying).
    mono: str | None
    max_notes: int = 3
    # Notes below this are usually bass leaking into the stem (the bass staff
    # already covers that range), so they're dropped.
    min_pitch: int = 0
    max_pitch: int = 127
    grand_staff: bool = False
    # Bass is conventionally written an octave above how it sounds (8vb clef).
    written_octave_up: bool = False


# Score order, top to bottom.
STEMS: dict[str, StemSpec] = {
    "vocals": StemSpec(
        "Vocals (melody)",
        "Voc.",
        instrument.Vocalist,
        mono="top",
        min_pitch=45,
        max_pitch=84,  # C6: above that it's vocal chops/effects, not singing
    ),
    "other": StemSpec(
        "Synth / Other",
        "Syn.",
        lambda: instrument.Instrument("Synth"),
        mono=None,
        min_pitch=48,
    ),
    "guitar": StemSpec(
        "Guitar", "Gtr.", instrument.ElectricGuitar, mono=None, min_pitch=40
    ),
    "piano": StemSpec(
        "Piano", "Pno.", instrument.Piano, mono=None, max_notes=3, grand_staff=True
    ),
    "bass": StemSpec(
        "Bass",
        "Bass",
        instrument.ElectricBass,
        mono="bottom",
        max_pitch=55,  # G3: higher detections are overtones / kick bleed
        written_octave_up=True,
    ),
}


# ------------------------------------------------------------ playback synth

SOUNDFONT = os.environ.get("SOUNDFONT", "/usr/share/sounds/sf2/FluidR3_GM.sf2")
PLAYBACK_RATE = 44100

# General MIDI programs offered in the app's instrument picker.
GM_CHOICES = {
    0: "Grand Piano",
    4: "Electric Piano",
    16: "Organ",
    24: "Nylon Guitar",
    27: "Clean Electric Guitar",
    33: "Electric Bass",
    38: "Synth Bass",
    48: "Strings",
    52: "Choir",
    56: "Trumpet",
    65: "Alto Sax",
    73: "Flute",
    80: "Square Lead",
    81: "Saw Lead",
    89: "Warm Pad",
}
DEFAULT_PROGRAM = {"vocals": 73, "other": 81, "guitar": 27, "piano": 0, "bass": 38}


def _write_playback_midi(parts: list[stream.Part], bpm: float, transpose: int, path: Path):
    """MIDI that sounds like the sheet: same quantized notes, at the song's tempo
    (the sheet hides the tempo mark), at sounding pitch."""
    s = stream.Score()
    for part in parts:
        c = copy.deepcopy(part)
        if transpose:
            c.transpose(transpose, inPlace=True)
        c.insert(0, tempo.MetronomeMark(number=bpm))
        s.insert(0, c)
    s.write("midi", fp=str(path))


def _render_synth(job_dir: Path, stem: str, program: int) -> None:
    """play_<stem>.mid -> synth_<stem>.wav using the given GM instrument."""
    mid = mido.MidiFile(job_dir / f"play_{stem}.mid")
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
    synth_mid = job_dir / f"synth_{stem}.mid"
    mid.save(synth_mid)
    subprocess.run(
        [
            "fluidsynth", "-ni", "-q", "-g", "0.7", "-r", str(PLAYBACK_RATE),
            "-F", str(job_dir / f"synth_{stem}.wav"), SOUNDFONT, str(synth_mid),
        ],
        check=True,
        capture_output=True,
    )


def _ensure_checkpoint() -> None:
    # The library would shell out to wget; download it ourselves instead.
    if CHECKPOINT.exists() and CHECKPOINT.stat().st_size > 1.6e8:
        return
    CHECKPOINT.parent.mkdir(exist_ok=True)
    print(f"Downloading model checkpoint to {CHECKPOINT} (~165 MB)...")
    tmp = CHECKPOINT.with_suffix(".part")
    urllib.request.urlretrieve(CHECKPOINT_URL, tmp)
    tmp.rename(CHECKPOINT)


# The library hard-codes batch_size=1 (one 10 s chunk per GPU call); batching
# 16 chunks makes transcription ~4x faster.
_pti_forward = _pti.forward
_pti.forward = lambda model, x, batch_size: _pti_forward(model, x, batch_size=16)

_ensure_checkpoint()
DEVICE = "cuda" if torch.cuda.is_available() else "cpu"
print(f"Loading piano transcription model on {DEVICE}...")
transcriptor = PianoTranscription(device=DEVICE, checkpoint_path=str(CHECKPOINT))

print("Loading Demucs source separation model (htdemucs_6s)...")
separator = get_model("htdemucs_6s").to(DEVICE).eval()
# separator.sources == ['drums', 'bass', 'other', 'vocals', 'guitar', 'piano']

app = FastAPI()
app.mount("/files", StaticFiles(directory=OUTPUT), name="files")


# ---------------------------------------------------------------- audio / AI


def _separate(audio_path: Path) -> dict[str, np.ndarray]:
    """All Demucs stems as stereo float32 (2, samples) @ 44.1k, keyed by name."""
    wav, _ = librosa.load(str(audio_path), sr=separator.samplerate, mono=False)
    if wav.ndim == 1:
        wav = np.stack([wav, wav])
    mix = torch.from_numpy(wav[:2]).float()
    # Same normalization the demucs CLI does.
    ref = mix.mean(0)
    mean, std = ref.mean(), ref.std() + 1e-8
    with torch.no_grad():
        sources = apply_model(
            separator, ((mix - mean) / std)[None], device=DEVICE, split=True, overlap=0.25
        )[0]
    sources = (sources * std + mean).cpu().numpy()
    return {name: sources[i] for i, name in enumerate(separator.sources)}


def _rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(np.square(x))))


def _transcribe_audio(stereo: np.ndarray, midi_path: Path) -> list[dict]:
    audio = librosa.resample(
        stereo.mean(0), orig_sr=separator.samplerate, target_sr=sample_rate
    )
    return list(transcriptor.transcribe(audio, str(midi_path))["est_note_events"])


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


def _clean(events: list[dict], spec: StemSpec, simplify: bool) -> list[dict]:
    events = [e for e in events if spec.min_pitch <= e["midi_note"] <= spec.max_pitch]
    if simplify:
        events = [e for e in events if e["offset_time"] - e["onset_time"] >= MIN_NOTE_SEC]
    if spec.mono:
        events = _monophonic(events, spec.mono)
    return events


# ------------------------------------------------------------------- score


def _q(seconds: float, beats_per_sec: float) -> float:
    """Seconds -> quarterLength snapped to the grid."""
    return round(seconds * beats_per_sec * GRID) / GRID


def _spell(midi: int, flats: bool) -> pitch.Pitch:
    p = pitch.Pitch(midi=midi)
    if flats and p.accidental is not None and p.accidental.name == "sharp":
        p = p.getEnharmonic()
    return p


def _build_staff(
    events: list[dict],
    bps: float,
    k: key.Key,
    *,
    name: str,
    abbrev: str,
    inst: instrument.Instrument,
    staff_clef: clef.Clef,
    max_notes: int | None,
    keep_top: bool,
    transpose: int = 0,
) -> stream.Part:
    flats = k.sharps < 0
    part = stream.Part()

    # Group notes that start on the same grid position into chords.
    groups: dict[float, list] = {}
    for ev in events:
        start = _q(ev["onset_time"], bps)
        dur = max(1 / GRID, _q(ev["offset_time"], bps) - start)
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
    inst.partName = name
    inst.partAbbreviation = abbrev
    staff.partName = name
    staff.partAbbreviation = abbrev
    staff.insert(0, inst)
    staff.insert(0, staff_clef)
    staff.insert(0, key.KeySignature(k.sharps))
    staff.insert(0, meter.TimeSignature("4/4"))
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


def _build_score(
    stem_events: dict[str, list[dict]], bpm: float, title: str, simplify: bool
) -> tuple[stream.Score, key.Key, dict[str, list[stream.Part]]]:
    bps = bpm / 60.0
    k = _detect_key([e for evs in stem_events.values() for e in evs])

    score = stream.Score()
    score.metadata = metadata.Metadata(title=title, composer="")
    stem_parts: dict[str, list[stream.Part]] = {}

    for stem_name, spec in STEMS.items():  # keeps the score order
        events = stem_events.get(stem_name)
        if not events:
            continue
        max_notes = (spec.max_notes if simplify else None) if not spec.mono else None
        if spec.grand_staff:
            rh = _build_staff(
                [e for e in events if e["midi_note"] >= SPLIT_PITCH], bps, k,
                name=f"{spec.name} RH", abbrev=f"{spec.abbrev} RH",
                inst=spec.make_instrument(), staff_clef=clef.TrebleClef(),
                max_notes=max_notes, keep_top=True,
            )
            lh = _build_staff(
                [e for e in events if e["midi_note"] < SPLIT_PITCH], bps, k,
                name=f"{spec.name} LH", abbrev=f"{spec.abbrev} LH",
                inst=spec.make_instrument(), staff_clef=clef.BassClef(),
                max_notes=2 if simplify else None, keep_top=False,
            )
            score.insert(0, rh)
            score.insert(0, lh)
            score.insert(0, layout.StaffGroup([rh, lh], symbol="brace"))
            stem_parts[stem_name] = [rh, lh]
        else:
            staff = _build_staff(
                    events, bps, k,
                    name=spec.name, abbrev=spec.abbrev,
                    inst=spec.make_instrument(),
                    staff_clef=clef.Bass8vbClef()
                    if spec.written_octave_up
                    else _auto_clef(events),
                    max_notes=max_notes, keep_top=True,
                    transpose=12 if spec.written_octave_up else 0,
            )
            score.insert(0, staff)
            stem_parts[stem_name] = [staff]
    return score, k, stem_parts


_SVG = "{http://www.w3.org/2000/svg}"
_XLINK_HREF = "{http://www.w3.org/1999/xlink}href"
_TRANSLATE = re.compile(r"translate\((-?[\d.]+),\s*(-?[\d.]+)\)")
_PATH_Y = re.compile(r"M\s*-?[\d.]+\s+(-?[\d.]+)")


def _layout_positions(svg: str, page: int) -> dict[str, dict]:
    """Where every note/rest sits on a rendered page, as fractions of the page
    (so they map onto the PNG at any size), plus its system's vertical extent
    for drawing the playback cursor."""
    root = ET.fromstring(svg)
    inner = root.find(f"{_SVG}svg")
    _, _, vb_w, vb_h = (float(v) for v in inner.get("viewBox").split())
    margin = inner.find(f"{_SVG}g")
    mx, my = (float(v) for v in _TRANSLATE.search(margin.get("transform")).groups())

    out: dict[str, dict] = {}
    for system in root.iter(f"{_SVG}g"):
        if system.get("class") != "system":
            continue
        staff_ys = sorted(
            float(m.group(1))
            for staff in system.iter(f"{_SVG}g")
            if staff.get("class") == "staff"
            for path in staff.findall(f"{_SVG}path")
            if (m := _PATH_Y.match(path.get("d", "")))
        )
        if not staff_ys:
            continue
        # Distance between two lines of one staff = the notehead height.
        gaps = [b - a for a, b in zip(staff_ys, staff_ys[1:]) if b - a > 1]
        spacing = min(gaps) if gaps else 180.0
        top, bottom = staff_ys[0] - spacing, staff_ys[-1] + spacing
        for el in system.iter(f"{_SVG}g"):
            cls = el.get("class")
            if cls not in ("note", "rest"):
                continue
            use = next(el.iter(f"{_SVG}use"), None)  # notehead / rest glyph
            if use is None or not (m := _TRANSLATE.search(use.get("transform", ""))):
                continue
            x, y = float(m.group(1)), float(m.group(2))
            out[el.get("id")] = {
                "page": page,
                "x": (x + mx) / vb_w,
                "y": (y + my) / vb_h,
                "w": 1.3 * spacing / vb_w,
                "h": spacing / vb_h,
                "top": (top + my) / vb_h,
                "bottom": (bottom + my) / vb_h,
                "pad": 0.4 * spacing / vb_w,
            }
    return out


def _follow_data(timemap: list[dict], layout: dict[str, dict], bpm: float) -> dict:
    """Timing for the app to highlight sounding notes and move a cursor.

    notes:  [page, x, y, w, h, start_s, end_s]  (x/y = notehead top-left, 0..1)
    cursor: [time_s, page, x, top, bottom]      (one per rhythmic event)
    """
    sec_per_quarter = 60.0 / bpm
    starts: dict[str, float] = {}
    notes, cursor = [], []
    r = lambda v: round(v, 4)  # noqa: E731
    for ev in timemap:
        t = ev["qstamp"] * sec_per_quarter
        onsets = [i for i in ev.get("on", []) + ev.get("restsOn", []) if i in layout]
        if onsets:
            first = min((layout[i] for i in onsets), key=lambda p: (p["page"], p["x"]))
            cursor.append(
                [r(t), first["page"], r(first["x"] - first["pad"]), r(first["top"]), r(first["bottom"])]
            )
        for i in ev.get("on", []):
            starts[i] = t
        for i in ev.get("off", []):
            if i in starts and i in layout:
                p = layout[i]
                notes.append(
                    [p["page"], r(p["x"]), r(p["y"] - p["h"] / 2), r(p["w"]), r(p["h"]), r(starts.pop(i)), r(t)]
                )
    return {"notes": notes, "cursor": cursor}


def _render_pages(
    musicxml_path: Path, out_dir: Path, bpm: float
) -> tuple[list[str], dict]:
    # Requests run in a worker thread, where verovio can't locate its bundled
    # fonts on its own, so point it at them explicitly.
    tk = verovio.toolkit(False)
    tk.setResourcePath(str(Path(verovio.__file__).parent / "data"))
    tk.setOptions(
        {
            "pageWidth": 2100,
            "pageHeight": 2970,
            "scale": 40,
            "adjustPageHeight": False,
            "breaks": "auto",
            "spacingSystem": 6,
            "spacingStaff": 8,
            "spacingLinear": 0.15,
            "spacingNonLinear": 0.5,
        }
    )
    if not tk.loadFile(str(musicxml_path)):
        raise RuntimeError("verovio could not load the MusicXML")
    names = []
    layout: dict[str, dict] = {}
    for page in range(1, tk.getPageCount() + 1):
        svg = tk.renderToSVG(page)
        layout.update(_layout_positions(svg, page - 1))
        name = f"page_{page}.png"
        cairosvg.svg2png(
            bytestring=svg.encode(),
            write_to=str(out_dir / name),
            background_color="white",
            output_width=1240,
        )
        names.append(name)

    timemap = tk.renderToTimemap({"includeRests": True})
    if isinstance(timemap, str):
        timemap = json.loads(timemap)
    return names, _follow_data(timemap, layout, bpm)


# --------------------------------------------------------------------- API


class _Timer:
    """Logs how long each pipeline step takes."""

    def __init__(self):
        self.t = time.perf_counter()

    def lap(self, label: str):
        now = time.perf_counter()
        print(f"  [{now - self.t:6.1f}s] {label}", flush=True)
        self.t = now


@app.get("/health")
def health():
    return {"ok": True, "device": DEVICE}


@app.post("/transcribe")
def transcribe(
    file: UploadFile = File(...),
    # Comma-separated subset of STEMS, e.g. "vocals" for a melody-only sheet.
    instruments: str = Form(",".join(STEMS)),
    simplify: bool = Form(True),
):
    wanted = [s.strip() for s in instruments.split(",") if s.strip() in STEMS]
    if not wanted:
        raise HTTPException(400, f"Pick at least one of: {', '.join(STEMS)}")

    job_id = uuid.uuid4().hex[:12]
    job_dir = OUTPUT / job_id
    job_dir.mkdir()
    base = f"/files/{job_id}"
    suffix = Path(file.filename or "audio.mp3").suffix or ".mp3"
    audio_path = job_dir / f"input{suffix}"
    with audio_path.open("wb") as f:
        shutil.copyfileobj(file.file, f)

    try:
        full_mix, _ = librosa.load(str(audio_path), sr=sample_rate, mono=True)
    except Exception as e:  # noqa: BLE001
        raise HTTPException(400, f"Could not decode audio: {e}") from e

    # Tempo from the full mix: drums make beat tracking much more reliable.
    timer = _Timer()
    tempo_est, _ = librosa.beat.beat_track(y=full_mix, sr=sample_rate)
    bpm = float(np.atleast_1d(tempo_est)[0]) or 120.0
    mix_rms = _rms(full_mix)

    timer.lap("decode + tempo")
    stems = _separate(audio_path)
    # Kept as an optional backing track for playback.
    sf.write(job_dir / "drums.wav", stems["drums"].T, separator.samplerate)
    timer.lap("demucs separation")
    stem_events: dict[str, list[dict]] = {}
    parts_info, skipped = [], []
    for name in wanted:
        audio = stems[name]
        # Saved so the user can hear what the transcriber actually got.
        sf.write(job_dir / f"{name}.wav", audio.T, separator.samplerate)
        audio_url = f"{base}/{name}.wav"

        loudness = _rms(audio) / (mix_rms + 1e-8)
        if loudness < MIN_STEM_RMS_RATIO:
            skipped.append({"stem": name, "reason": "nearly silent", "audio": audio_url})
            continue
        events = _clean(
            _transcribe_audio(audio, job_dir / f"{name}.mid"), STEMS[name], simplify
        )
        if len(events) < MIN_STEM_NOTES:
            skipped.append({"stem": name, "reason": "too few notes", "audio": audio_url})
            continue
        stem_events[name] = events
        timer.lap(f"transcribe {name}")
        parts_info.append(
            {"stem": name, "name": STEMS[name].name, "notes": len(events), "audio": audio_url}
        )

    if not stem_events:
        raise HTTPException(422, "No usable notes in the selected instruments")

    score, detected_key, stem_parts = _build_score(
        stem_events, bpm, Path(file.filename or "Untitled").stem, simplify
    )
    timer.lap("build score")
    xml_path = job_dir / "score.musicxml"
    score.write("musicxml", fp=str(xml_path))
    all_parts = [p for name in stem_parts for p in stem_parts[name]]
    _write_playback_midi(all_parts, bpm, 0, job_dir / "score.mid")
    timer.lap("write musicxml + midi")

    # One synthesized track per instrument, at sounding pitch (bass is
    # written an octave up on the sheet).
    def synth(name: str):
        down = -12 if STEMS[name].written_octave_up else 0
        _write_playback_midi(stem_parts[name], bpm, down, job_dir / f"play_{name}.mid")
        _render_synth(job_dir, name, DEFAULT_PROGRAM[name])

    with ThreadPoolExecutor() as pool:
        list(pool.map(synth, stem_parts))
    for info in parts_info:
        info["synth"] = f"{base}/synth_{info['stem']}.wav"
        info["program"] = DEFAULT_PROGRAM[info["stem"]]
    timer.lap("synthesize playback")

    pages, follow = _render_pages(xml_path, job_dir, bpm)
    timer.lap(f"render {len(pages)} pages")
    return {
        "id": job_id,
        "bpm": round(bpm, 1),
        "key": f"{detected_key.tonic.name} {detected_key.mode}",
        "parts": parts_info,
        "skipped": skipped,
        "pages": [f"{base}/{p}" for p in pages],
        "midi": f"{base}/score.mid",
        "musicxml": f"{base}/score.musicxml",
        "drums": f"{base}/drums.wav",
        "follow": follow,
        "programs": GM_CHOICES,
    }


@app.post("/jobs/{job_id}/instrument")
def change_instrument(job_id: str, stem: str = Form(...), program: int = Form(...)):
    """Re-synthesize one track with a different General MIDI instrument."""
    job_dir = OUTPUT / job_id
    if (
        not re.fullmatch(r"[0-9a-f]{12}", job_id)
        or stem not in STEMS
        or not (job_dir / f"play_{stem}.mid").exists()
    ):
        raise HTTPException(404, "Unknown job or instrument")
    if not 0 <= program <= 127:
        raise HTTPException(400, "program must be 0-127")
    _render_synth(job_dir, stem, program)
    # Query string busts any client-side cache of the previous render.
    return {"synth": f"/files/{job_id}/synth_{stem}.wav?p={program}"}

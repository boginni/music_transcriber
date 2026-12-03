"""Layered pipeline: find the instruments in a mix, then cut each one out.

  1. detect   PE-A-Frame (Meta, 2025, Apache-2.0) scores every audio frame
              against a text description of each instrument MuScriptor can
              write ("piano", "electric bass guitar", ...). An instrument
              that sounds for long enough is in the song.
  2. isolate  SAM Audio (Meta, 2025, SAM license, gated) separates each found
              instrument from the mix, prompted with the same description.
  3. MuScriptor then transcribes each isolated instrument on its own, told
              which instrument it is hearing (see pipeline.py).

Both models share the DAC-VAE audio codec at 48 kHz; the rest of the server
works at 44.1 kHz stereo, so audio is resampled on the way in and out.
"""

from dataclasses import dataclass

import numpy as np
import torch

from ..config import SR
from ..progress import progress
from .io import resample
from .models import DEVICE, autocast, models

# What each MuScriptor label is called in the text prompts. Both models were
# trained on short lowercase noun phrases ("a dog barking", "piano").
PROMPTS: dict[str, str] = {
    "voice": "singing voice",
    "flutes": "flute",
    "oboe": "oboe",
    "english_horn": "english horn",
    "clarinet": "clarinet",
    "bassoon": "bassoon",
    "soprano_and_alto_sax": "alto saxophone",
    "tenor_sax": "tenor saxophone",
    "baritone_sax": "baritone saxophone",
    "french_horn": "french horn",
    "trumpet": "trumpet",
    "trombone": "trombone",
    "tuba": "tuba",
    "brass_section": "brass section",
    "synth_lead": "synthesizer lead melody",
    "synth_pad": "synthesizer pad",
    "orchestra_hit": "orchestra hit",
    "chromatic_percussion": "glockenspiel and bells",
    "timpani": "timpani",
    "acoustic_guitar": "acoustic guitar",
    "clean_electric_guitar": "clean electric guitar",
    "distorted_electric_guitar": "distorted electric guitar",
    "acoustic_piano": "piano",
    "electric_piano": "electric piano",
    "organ": "organ",
    "orchestral_harp": "harp",
    "violin": "violin",
    "viola": "viola",
    "cello": "cello",
    "string_ensemble": "string section",
    "synth_strings": "synthesizer strings",
    "contrabass": "double bass",
    "acoustic_bass": "acoustic bass guitar",
    "electric_bass": "electric bass guitar",
    # Not written on a staff, but isolated for playback.
    "drums": "drums",
}

# Styles, scored like instruments (share of the clip): the style decides
# which separation suits the song (see recommend). Checked on two songs: a
# solo piano piece scored solo_piano 0.9-1.0 and electronic 0.0; an
# electronic track electronic 1.0 (and orchestral 0.4-0.8: it has
# orchestral layers).
STYLES: dict[str, str] = {
    "electronic": "electronic music",
    "rock_pop": "pop rock band with electric guitars and drums",
    "jazz": "jazz band",
    "orchestral": "orchestral music",
    "solo_piano": "solo piano music",
}
STYLE_MIN_SHARE = 0.3  # below this for every style: unknown

# Instruments the detector can't tell apart well: piano music scores ~0.95 for
# "electric piano" too. In each frame only the most likely one of a family
# counts, so a solo piano doesn't also come out as an electric piano (two
# instruments of one family playing together then need naming as hints).
FAMILIES: list[set[str]] = [
    {"acoustic_piano", "electric_piano", "organ"},
    {"acoustic_guitar", "clean_electric_guitar", "distorted_electric_guitar"},
    {"contrabass", "acoustic_bass", "electric_bass", "tuba"},
    {"violin", "viola", "cello", "string_ensemble"},
    {"synth_lead", "synth_pad", "synth_strings"},
    {"soprano_and_alto_sax", "tenor_sax", "baritone_sax"},
    {"french_horn", "trumpet", "trombone", "brass_section"},
    {"oboe", "english_horn", "clarinet"},
]

# Detection: a frame "has" an instrument above this probability (PE-A-Frame's
# own span threshold), and an instrument is in the song when it sounds in at
# least MIN_SHARE of it, or MIN_SECONDS for long songs.
FRAME_THRESHOLD = 0.3
MIN_SHARE = 0.08
MIN_SECONDS = 12.0
DETECT_WINDOW_S = 30.0  # PE-A-Frame sees the song in windows this long

# Pre-checked in the app's instrument choice (the user confirms before the
# slow isolation): the most present ones, at most SUGGEST_MAX pitched plus
# drums. The detector over-hears in dense mixes (an electronic song came out
# as 22 instruments), so the rest is left for the user to tick.
SUGGEST_SHARE = 0.35
SUGGEST_MAX = 5

# Isolation: SAM Audio separates whole windows at once; neighbouring windows
# overlap and are crossfaded so the seams don't click.
ISOLATE_WINDOW_S = 25.0
ISOLATE_OVERLAP_S = 2.0
# SAM Audio large needs ~7 GB for its weights plus working memory that grows
# with the window: ~4.5 GB for 25 s. With less VRAM free (other apps), it
# works in shorter windows, down to ISOLATE_MIN_WINDOW_S.
# Per SAM Audio size, measured on an RTX 5070 Ti (weights; peak for a 25 s
# window; load from disk; time per window): large 6.9 GB, 11.7 GB, 32 s,
# 6.7 s; base 3.2 GB, 8.0 GB, 21 s, 4.4 s; small 1.9 GB, 6.7 GB, 14 s, 3.5 s.
# The window's cost (codec, text encoder, activations) is about the same.
ISOLATE_WEIGHTS_GB = {"large": 7.2, "base": 3.5, "small": 2.2}
ISOLATE_GB_PER_S = dict.fromkeys(ISOLATE_WEIGHTS_GB, 4.5 / 25)
ISOLATE_MIN_WINDOW_S = 8.0
ISOLATE_BATCH = 1  # windows per GPU call (2 needs ~3 GB more)


@dataclass
class Detection:
    id: str
    share: float  # fraction of the song it sounds in
    seconds: float
    peak: float  # highest frame probability

    def to_json(self) -> dict:
        return {"id": self.id, "share": round(self.share, 3),
                "seconds": round(self.seconds, 1), "peak": round(self.peak, 3)}


# ---------------------------------------------------------------- detection


@torch.inference_mode()
def shares(
    audio: np.ndarray, labels: list[str], size: str = "large",
) -> dict[str, tuple[float, float, float]]:
    """How much of `audio` (stereo SR) each instrument sounds in, heard by
    PE-A-Frame `size`: {label: (share 0..1, seconds, peak frame probability)}."""
    models.use("detector")
    model, transform = models.detector(size)
    sr = transform.audio_processor.sampling_rate
    mono = resample(torch.from_numpy(audio).mean(0), SR, sr)

    with autocast():
        text = transform(text=[PROMPTS.get(x) or STYLES[x] for x in labels]).to(DEVICE)
        text_out = model._get_text_output(text["input_ids"], text["attention_mask"])
        text_embeds = model.text_head(text_out.pooler_output)  # (labels, D)

        window = int(DETECT_WINDOW_S * sr)
        probs = []
        for start in range(0, mono.numel(), window):
            progress.update(start / mono.numel())
            chunk = mono[start:start + window]
            if chunk.numel() < sr // 2:
                break
            batch = transform(audio=[chunk[None]], sampling_rate=sr).to(DEVICE)
            out = model.audio_model(batch["input_values"], batch.get("padding_mask"))
            audio_embeds = model.audio_head(out.last_hidden_state)[0]  # (frames, D)
            logits = audio_embeds @ text_embeds.T * model.logit_scale + model.logit_bias
            probs.append(logits.float().sigmoid().cpu())
    probs = torch.cat(probs)  # (frames, labels)

    seconds_per_frame = mono.numel() / sr / probs.shape[0]
    present = probs > FRAME_THRESHOLD
    for family in FAMILIES:
        cols = [i for i, x in enumerate(labels) if x in family]
        if len(cols) > 1:
            best = probs[:, cols].argmax(1)
            for j, col in enumerate(cols):
                present[:, col] &= best == j
    return {
        label: (
            float(present[:, i].float().mean()),
            float(present[:, i].sum()) * seconds_per_frame,
            float(probs[:, i].max()),
        )
        for i, label in enumerate(labels)
    }


def detect(mix: np.ndarray, candidates: list[str] | None = None) -> list[Detection]:
    """Instruments heard in `mix` (stereo SR), most present first.
    `candidates` limits which ones are looked for (default: all)."""
    return analyze(mix, candidates).instruments


@dataclass
class Analysis:
    instruments: list[Detection]  # most present first
    styles: dict[str, float]  # style -> share of the clip

    @property
    def style(self) -> str | None:
        """The most present style, or None if none is clear."""
        best = max(self.styles, key=self.styles.__getitem__, default=None)
        return best if best and self.styles[best] >= STYLE_MIN_SHARE else None


def analyze(mix: np.ndarray, candidates: list[str] | None = None, size: str = "large") -> Analysis:
    """Instruments and style of `mix` (stereo SR), in one pass of PE-A-Frame
    `size` (large | base | small)."""
    labels = candidates or list(PROMPTS)
    scores = shares(mix, labels + list(STYLES), size)
    found = []
    for label in labels:
        share, seconds, peak = scores[label]
        print(f"    {label:28s} share {share:5.1%}  peak {peak:.2f}")
        if share >= MIN_SHARE or seconds >= MIN_SECONDS:
            found.append(Detection(label, share, seconds, peak))
    styles = {s: round(scores[s][0], 3) for s in STYLES}
    print(f"    styles: {styles}")
    return Analysis(sorted(found, key=lambda d: d.share, reverse=True), styles)


@dataclass
class Recommendation:
    separation: str  # none | instruments
    instruments: list[str]  # to name (raw) or isolate (instruments)
    reason: str  # electronic | solo | ensemble


def recommend(analysis: Analysis) -> Recommendation:
    """How to transcribe a clip, from its analysis (the user can change it).

    Electronic music: MuScriptor on the raw mix, told the instruments.
    Isolating synths blurs them (SAM Audio can't tell two synths apart) and
    on one electronic song the raw mix matched a reference transcription
    much better. A single instrument: the raw recording too (isolating only
    loses detail). Otherwise, each instrument isolated."""
    chosen = suggested(analysis.instruments)
    pitched = [i for i in chosen if i != "drums"]
    if analysis.styles.get("electronic", 0) >= 0.5:
        return Recommendation("none", pitched, "electronic")
    if len(pitched) <= 1:
        return Recommendation("none", pitched, "solo")
    return Recommendation("instruments", chosen, "ensemble")


def suggested(found: list[Detection]) -> list[str]:
    """The detections worth isolating by default (see SUGGEST_SHARE)."""
    pitched = [d.id for d in found if d.id != "drums" and d.share >= SUGGEST_SHARE]
    drums = [d.id for d in found if d.id == "drums" and d.share >= SUGGEST_SHARE]
    return pitched[:SUGGEST_MAX] + drums


def sounds_like(cut: np.ndarray, label: str, candidates: list[str]) -> str:
    """Which of `candidates` an isolated cut sounds most like.

    The detector sometimes hears an instrument that isn't there (a piano's
    low notes as "double bass"), and SAM Audio then cuts out the piano's low
    notes as that instrument; the detector, hearing the cut alone, says
    piano. A real cut sounds most like its own instrument."""
    scores = shares(cut, candidates)
    best = max(scores, key=lambda x: scores[x][0])
    return label if scores[label][0] >= scores[best][0] else best


# ---------------------------------------------------------------- isolation


def isolate_window_s(available_gb: float, size: str = "large") -> float:
    """The longest window SAM Audio `size` can separate in `available_gb` of VRAM."""
    fits = (available_gb - ISOLATE_WEIGHTS_GB[size]) / ISOLATE_GB_PER_S[size]
    return max(ISOLATE_MIN_WINDOW_S, min(ISOLATE_WINDOW_S, float(int(fits))))


@torch.inference_mode()
def isolate(mix: np.ndarray, label: str, size: str = "large") -> np.ndarray:
    """`label`'s instrument cut out of `mix` (stereo 44.1k), same shape, by
    SAM Audio `size` (large | base | small)."""
    return isolate_text(mix, PROMPTS[label], size)


def isolate_text(mix: np.ndarray, description: str, size: str = "large") -> np.ndarray:
    """Whatever matches `description` (any text) cut out of `mix`, as
    `isolate`.

    SAM Audio works on mono; the result is copied to both channels."""
    available = models.use(
        "isolator",
        need_gb=ISOLATE_WEIGHTS_GB[size] + ISOLATE_GB_PER_S[size] * ISOLATE_MIN_WINDOW_S,
    )
    window_s = isolate_window_s(available, size)
    if window_s < ISOLATE_WINDOW_S:
        print(f"    {available:.1f} GB free: isolating in {window_s:.0f} s windows")
    model, processor = models.isolator(size)
    sr = processor.audio_sampling_rate
    mono = resample(torch.from_numpy(mix).mean(0), SR, sr)
    n = mono.numel()

    window = int(window_s * sr)
    overlap = int(ISOLATE_OVERLAP_S * sr)
    hop = window - overlap
    starts = list(range(0, max(n - overlap, 1), hop))

    out = torch.zeros(n)
    weight = torch.zeros(n)
    fade = torch.linspace(0, 1, overlap) if overlap else torch.ones(0)
    torch.manual_seed(0)  # SAM Audio starts from noise: same song, same cut
    for b in range(0, len(starts), ISOLATE_BATCH):
        progress.update(b / len(starts))
        group = starts[b:b + ISOLATE_BATCH]
        chunks = [mono[s:s + window][None] for s in group]
        batch = processor(audios=chunks, descriptions=[description] * len(chunks)).to(DEVICE)
        with autocast():
            result = model.separate(batch, predict_spans=False, reranking_candidates=1)
        for s, target in zip(group, result.target, strict=True):
            t = target.float().reshape(-1).cpu()[: min(window, n - s)]
            w = torch.ones_like(t)
            if s > 0 and overlap:
                w[:overlap] = fade[: len(t)][:overlap]
            if s + window < n and overlap and len(t) > overlap:
                w[-overlap:] = torch.minimum(w[-overlap:], fade.flip(0))
            out[s:s + len(t)] += t * w
            weight[s:s + len(t)] += w
    out = out / weight.clamp_min(1e-6)

    back = resample(out, sr, SR)
    back = torch.nn.functional.pad(back, (0, max(0, mix.shape[1] - back.numel())))[: mix.shape[1]]
    return np.ascontiguousarray(np.stack([back.numpy()] * 2), dtype=np.float32)

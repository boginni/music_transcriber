"""Paths and settings (environment variables override the defaults)."""

import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent  # server/
OUTPUT = Path(os.environ.get("TRANSCRIBER_OUTPUT", ROOT / "output"))
MODELS_DIR = ROOT / "models"

SR = 44100  # working rate for recordings, stems and beat tracking

MUSCRIPTOR_MODEL = os.environ.get("MUSCRIPTOR_MODEL", "large")  # small | medium | large
DETECTOR_MODEL = os.environ.get("DETECTOR_MODEL", "pe-a-frame-large")
# SAM Audio sizes, chosen per transcription; ISOLATOR is the default.
ISOLATOR_MODELS = {
    "large": "facebook/sam-audio-large",
    "base": "facebook/sam-audio-base",
    "small": "facebook/sam-audio-small",
}
ISOLATOR = os.environ.get("ISOLATOR", "large")

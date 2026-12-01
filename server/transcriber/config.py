"""Paths and settings (environment variables override the defaults)."""

import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent  # server/
OUTPUT = Path(os.environ.get("TRANSCRIBER_OUTPUT", ROOT / "output"))
MODELS_DIR = ROOT / "models"

SR = 44100  # working rate for recordings, stems and beat tracking

MUSCRIPTOR_MODEL = os.environ.get("MUSCRIPTOR_MODEL", "large")  # small | medium | large
DETECTOR_MODEL = os.environ.get("DETECTOR_MODEL", "pe-a-frame-large")
ISOLATOR_MODEL = os.environ.get("ISOLATOR_MODEL", "facebook/sam-audio-large")

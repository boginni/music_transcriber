"""YourMT3+ (Chang et al. 2024): a second multi-instrument transcriber.

It needs older libraries than the server (transformers 4.45, numpy 1.26), so
it runs in its own environment (workers/yourmt3) as a subprocess. While the
process lives, the model is loaded; closing it frees its VRAM (the server's
model registry does that like for any other model, see models.py).

It's light (~1 GB of VRAM, a 3-minute song in ~30 s) but names only 13
broad classes ("strings", "guitar", "synth lead", ...). `label` turns those
into the server's instrument labels, preferring ones the user named.
"""

import json
import os
import shutil
import subprocess
import tempfile
from collections.abc import Callable

import numpy as np
import soundfile as sf

from ..config import MODELS_DIR, ROOT, SR

WORKER_DIR = ROOT / "workers" / "yourmt3"
HOME = MODELS_DIR / "yourmt3"

# The labels each class can be, the default first (YourMT3 returns each
# class as one GM program: the class is the program range).
CLASSES: list[tuple[range, list[str]]] = [
    (range(0, 8), ["acoustic_piano", "electric_piano"]),
    (range(8, 16), ["chromatic_percussion"]),
    (range(16, 24), ["organ"]),
    (range(24, 28), ["clean_electric_guitar", "acoustic_guitar", "distorted_electric_guitar"]),
    (range(28, 32), ["distorted_electric_guitar", "clean_electric_guitar", "acoustic_guitar"]),
    (range(32, 40), ["electric_bass", "acoustic_bass", "contrabass"]),
    (
        range(40, 56),
        ["string_ensemble", "violin", "viola", "cello", "synth_strings", "orchestral_harp"],
    ),
    (range(56, 64), ["brass_section", "trumpet", "trombone", "french_horn", "tuba"]),
    (
        range(64, 72),
        ["soprano_and_alto_sax", "tenor_sax", "baritone_sax", "clarinet", "oboe", "english_horn", "bassoon"],
    ),
    (range(72, 80), ["flutes"]),
    (range(80, 88), ["synth_lead"]),
    (range(88, 96), ["synth_pad", "synth_strings"]),
    (range(100, 102), ["voice"]),
]


def label(program: int, named: list[str] | None = None) -> str:
    """The instrument label for a YourMT3 class: the first of its labels
    the user named, else the class's default."""
    for programs, labels in CLASSES:
        if program in programs:
            return next((lb for lb in labels if named and lb in named), labels[0])
    return "synth_pad"


class WorkerFailed(Exception):
    pass


class Worker:
    """The running subprocess, with YourMT3 loaded on the GPU."""

    def __init__(self, process: subprocess.Popen):
        self._process = process

    @classmethod
    def start(cls) -> "Worker":
        uv = shutil.which("uv")
        if uv is None:
            raise WorkerFailed("uv not found: it runs YourMT3's own environment")
        HOME.mkdir(parents=True, exist_ok=True)
        print("Starting YourMT3 (first start installs its environment and downloads it)...")
        process = subprocess.Popen(
            [uv, "run", "--quiet", "--project", str(WORKER_DIR), "python", str(WORKER_DIR / "worker.py"), str(HOME)],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            text=True,
            # Not the server's virtualenv: uv picks the worker's own.
            env={k: v for k, v in os.environ.items() if k != "VIRTUAL_ENV"} | {"WANDB_MODE": "disabled"},
        )
        worker = cls(process)
        try:
            worker._read(lambda _: None, until="ready")
        except BaseException:
            worker.close()
            raise
        return worker

    def transcribe(self, audio: np.ndarray, on_progress: Callable[[float], None]) -> list[dict]:
        """Notes in `audio` (stereo SR): {drum, program, pitch, onset, offset}."""
        with tempfile.NamedTemporaryFile(suffix=".wav") as f:
            sf.write(f.name, audio.T, SR, subtype="FLOAT")
            self._send({"wav": f.name})
            return self._read(on_progress, until="notes")["notes"]

    def _send(self, msg: dict) -> None:
        if self._process.poll() is not None or self._process.stdin is None:
            raise WorkerFailed("YourMT3 stopped")
        self._process.stdin.write(json.dumps(msg) + "\n")
        self._process.stdin.flush()

    def _read(self, on_progress: Callable[[float], None], until: str) -> dict:
        assert self._process.stdout is not None
        for line in self._process.stdout:
            msg = json.loads(line)
            if "error" in msg:
                raise WorkerFailed(f"YourMT3: {msg['error']}")
            if "progress" in msg:
                on_progress(msg["progress"])
            if until in msg:
                return msg
        raise WorkerFailed(f"YourMT3 stopped (exit code {self._process.wait()}); see the server log")

    def close(self) -> None:
        """Ends the process: its VRAM is freed."""
        if self._process.poll() is None:
            if self._process.stdin:
                self._process.stdin.close()
            try:
                self._process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                self._process.kill()
                self._process.wait()


"""Recordings as numpy arrays: stereo float32, shape (2, samples) @ SR."""

from pathlib import Path

import librosa
import numpy as np
import soundfile as sf
import torch
import torchaudio

from ..config import SR


def load_mix(path: Path) -> np.ndarray:
    """Any audio file librosa can decode, as stereo @ SR."""
    wav, _ = librosa.load(str(path), sr=SR, mono=False)
    if wav.ndim == 1:
        wav = np.stack([wav, wav])
    return np.ascontiguousarray(wav[:2], dtype=np.float32)


def read_wav(path: Path) -> np.ndarray:
    wav, _ = sf.read(path, dtype="float32", always_2d=True)
    return np.ascontiguousarray(wav.T)


def write_wav(path: Path, audio: np.ndarray) -> None:
    sf.write(path, audio.T, SR, subtype="PCM_16")


def rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(np.square(x))))


def resample(x: torch.Tensor, src: int, dst: int) -> torch.Tensor:
    return x if src == dst else torchaudio.functional.resample(x, src, dst)

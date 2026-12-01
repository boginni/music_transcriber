"""Demucs (htdemucs_6s): the recording split into six fixed stems."""

import numpy as np
import torch

from .models import DEVICE, models

STEMS = ("vocals", "other", "guitar", "piano", "bass", "drums")


def separate(mix: np.ndarray) -> dict[str, np.ndarray]:
    """Stems like `mix` (stereo SR), by name (see STEMS)."""
    from demucs.apply import apply_model

    models.use("separator")
    sep = models.separator()
    t = torch.from_numpy(mix)
    ref = t.mean(0)  # same normalization as the demucs CLI
    mean, std = ref.mean(), ref.std() + 1e-8
    with torch.no_grad():
        out = apply_model(sep, ((t - mean) / std)[None], device=DEVICE, split=True, overlap=0.25)[0]
    out = (out * std + mean).cpu().numpy()
    return {name: out[i] for i, name in enumerate(sep.sources)}

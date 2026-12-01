"""Every AI model the pipeline uses, loaded on first use and kept in VRAM
while it fits.

They don't all fit on a 16 GB card: SAM Audio alone needs ~11 GB while
separating. Each stage calls `models.use(...)` with the models it needs;
models that would leave too little room for them are unloaded first (least
recently used first), and load again from disk when next needed.

Everything runs on the GPU, in VRAM: there is no CPU fallback and nothing
is offloaded to system RAM. When a stage's models don't fit in the VRAM
that's free (other apps, e.g. games, use it too), `use` refuses with
NotEnoughGpuMemory instead of running slowly.

`gpu_lock` serializes requests: one transcription on the GPU at a time.
"""

import gc
import os
import threading
import time
import urllib.request

import torch

from ..config import DETECTOR_MODEL, ISOLATOR_MODEL, MODELS_DIR, MUSCRIPTOR_MODEL
from ..progress import progress

DEVICE = "cuda"

gpu_lock = threading.Lock()


class GpuUnavailable(Exception):
    pass


class NotEnoughGpuMemory(Exception):
    pass

# VRAM each model needs while working (weights + activations), in GB,
# measured on an RTX 5070 Ti with the large models in bfloat16.
WORKING_SET_GB = {
    "detector": 6.0,  # PE-A-Frame large, 30 s windows
    "isolator": 11.0,  # SAM Audio large, one 25 s window at a time
    "muscriptor": 5.0,
    "separator": 3.0,  # Demucs
    "piano": 2.0,
    "yourmt3": 2.0,  # its own process: ~1.1 GB peak plus a CUDA context
}


# What the app calls each model while it loads.
MODEL_NAMES = {
    "detector": "PE-A-Frame (instrument detector)",
    "isolator": "SAM Audio (instrument isolator)",
    "muscriptor": "MuScriptor",
    "separator": "Demucs",
    "piano": "piano model",
    "yourmt3": "YourMT3",
}

# Idle this long after a request, every model is unloaded (VRAM back to other
# apps); the next request loads what it needs again (10-30 s per model).
UNLOAD_AFTER_S = float(os.environ.get("UNLOAD_AFTER_S", "60"))


def _budget_gb() -> float:
    if env := os.environ.get("VRAM_BUDGET_GB"):
        return float(env)
    if not torch.cuda.is_available():
        return 0.0
    # Leave room for the desktop and CUDA's own context.
    return torch.cuda.get_device_properties(0).total_memory / 1e9 - 1.5

PIANO_CHECKPOINT = MODELS_DIR / "note_F1=0.9677_pedal_F1=0.9186.pth"
PIANO_CHECKPOINT_URL = (
    "https://zenodo.org/record/4034264/files/"
    "CRNN_note_F1%3D0.9677_pedal_F1%3D0.9186.pth?download=1"
)


class _Models:
    def __init__(self):
        self._lock = threading.Lock()
        self._loaded: dict[str, object] = {}
        self._used: dict[str, float] = {}  # name -> last use (monotonic)
        self._idle_timer: threading.Timer | None = None
        self.budget_gb = _budget_gb()
        self.available_gb = lambda: _available_gb()  # tests replace it

    def _get(self, name: str, load):
        with self._lock:
            if name not in self._loaded:
                progress.loading(MODEL_NAMES.get(name, name))
                try:
                    self._loaded[name] = load()
                finally:
                    progress.loading(None)
            self._used[name] = time.monotonic()
            return self._loaded[name]

    def unload_all(self) -> list[str]:
        """Frees the VRAM of every model; returns which were loaded."""
        with self._lock:
            names = list(self._loaded)
            for name in names:
                self._drop(name)
        gc.collect()
        free_cache()
        if names:
            print(f"Unloaded {', '.join(names)}")
        return names

    def unload_when_idle(self, after_s: float = UNLOAD_AFTER_S) -> None:
        """Unloads everything after `after_s` without a request (a new
        request in the meantime takes the GPU lock first and wins)."""
        if self._idle_timer:
            self._idle_timer.cancel()
        if after_s < 0:
            return

        def unload():
            if gpu_lock.acquire(blocking=False):
                try:
                    self.unload_all()
                finally:
                    gpu_lock.release()

        self._idle_timer = threading.Timer(after_s, unload)
        self._idle_timer.daemon = True
        self._idle_timer.start()

    def use(self, *names: str, need_gb: float | None = None) -> float:
        """Makes room for `names` (loaded on first access): unloads other
        models, least recently used first, until they fit both the budget
        and the VRAM actually free. `need_gb` overrides their working sets
        (a model that can work in less memory). Returns the VRAM available
        to them; raises NotEnoughGpuMemory if it's less than needed."""
        with self._lock:
            need = need_gb if need_gb is not None else sum(WORKING_SET_GB[n] for n in names)
            planned = sum(WORKING_SET_GB[n] for n in names)
            others = sorted((n for n in self._loaded if n not in names), key=self._used.get)
            while others and (
                planned + sum(WORKING_SET_GB[n] for n in others) > self.budget_gb
                or self.available_gb() < planned
            ):
                victim = others.pop(0)
                print(f"Unloading {victim} to make room for {', '.join(names)}")
                self._drop(victim)
                gc.collect()
                free_cache()
            gc.collect()
            free_cache()
            available = self.available_gb()
            if available < need:
                raise NotEnoughGpuMemory(
                    f"{' + '.join(names)} need{'s' if len(names) == 1 else ''} "
                    f"~{need:.0f} GB of GPU memory, only {available:.1f} GB is free. "
                    "Close other apps using the GPU (games, browsers with video) and retry."
                )
            return available

    def _drop(self, name: str) -> None:
        """Forgets a model; one running in its own process is ended."""
        model = self._loaded[name]
        del self._loaded[name]
        if close := getattr(model, "close", None):
            close()

    def loaded(self) -> list[str]:
        return list(self._loaded)

    def piano(self):
        """ByteDance high-resolution piano transcription (2020)."""
        return self._get("piano", _load_piano)

    def separator(self):
        """Demucs htdemucs_6s: six fixed stems."""
        return self._get("separator", _load_separator)

    def muscriptor(self):
        """MuScriptor (Kyutai/Mirelo 2026): multi-instrument transcription."""
        return self._get("muscriptor", _load_muscriptor)

    def detector(self):
        """PE-A-Frame (Meta 2025): (model, transform), audio frames vs. text."""
        return self._get("detector", _load_detector)

    def isolator(self):
        """SAM Audio (Meta 2025): (model, processor), text-prompted separation."""
        return self._get("isolator", _load_isolator)

    def yourmt3(self):
        """YourMT3+ (2024): multi-instrument, broad classes; a subprocess."""
        from .yourmt3 import Worker

        return self._get("yourmt3", Worker.start)


models = _Models()


def _available_gb() -> float:
    """VRAM this process can use: what's free on the card plus what it
    already holds (the loaded models' weights count toward their need)."""
    if not torch.cuda.is_available():
        raise GpuUnavailable("No CUDA GPU found: the models only run on the GPU")
    free, _ = torch.cuda.mem_get_info()
    return (free + torch.cuda.memory_reserved()) / 1e9


def gpu_status() -> dict | None:
    """The card's memory and load, for the app (whole card, every app)."""
    try:
        import pynvml

        pynvml.nvmlInit()
        handle = pynvml.nvmlDeviceGetHandleByIndex(0)
        mem = pynvml.nvmlDeviceGetMemoryInfo(handle)
        util = pynvml.nvmlDeviceGetUtilizationRates(handle)
        name = pynvml.nvmlDeviceGetName(handle)
    except Exception:  # noqa: BLE001 - no NVIDIA driver: nothing to show
        return None
    return {
        "name": name.decode() if isinstance(name, bytes) else name,
        "used_mb": mem.used // 2**20,
        "total_mb": mem.total // 2**20,
        "server_mb": torch.cuda.memory_reserved() // 2**20 if torch.cuda.is_initialized() else 0,
        "util": util.gpu,
        "models": models.loaded(),
    }


def free_cache() -> None:
    """Releases cached GPU blocks after a request (models stay loaded)."""
    if torch.cuda.is_available():
        torch.cuda.empty_cache()


def autocast():
    return torch.autocast("cuda", dtype=torch.bfloat16)


# ------------------------------------------------------------------ loaders


def _load_piano():
    import piano_transcription_inference.inference as pti
    from piano_transcription_inference import PianoTranscription

    # The library hard-codes batch_size=1 (one 10 s chunk per GPU call);
    # batching 16 chunks is ~4x faster.
    if not getattr(pti.forward, "_batched", False):
        forward = pti.forward
        pti.forward = lambda m, x, batch_size: forward(m, x, batch_size=16)
        pti.forward._batched = True
    if not (PIANO_CHECKPOINT.exists() and PIANO_CHECKPOINT.stat().st_size > 1.6e8):
        # The library would shell out to wget; download it ourselves instead.
        PIANO_CHECKPOINT.parent.mkdir(exist_ok=True)
        print(f"Downloading piano model checkpoint to {PIANO_CHECKPOINT} (~165 MB)...")
        tmp = PIANO_CHECKPOINT.with_suffix(".part")
        urllib.request.urlretrieve(PIANO_CHECKPOINT_URL, tmp)
        tmp.rename(PIANO_CHECKPOINT)
    print(f"Loading piano transcription model on {DEVICE}...")
    return PianoTranscription(device=DEVICE, checkpoint_path=str(PIANO_CHECKPOINT))


def _load_separator():
    from demucs.pretrained import get_model

    print("Loading Demucs source separation model (htdemucs_6s)...")
    return get_model("htdemucs_6s").to(DEVICE).eval()


def _load_muscriptor():
    import muscriptor.transcription_model as tm
    from muscriptor import TranscriptionModel

    # The loader reads the fp32 weights straight onto the GPU next to the
    # model, briefly needing ~2x the VRAM. Read them on the CPU.
    if not getattr(tm.load_file, "_on_cpu", False):
        load_file = tm.load_file
        tm.load_file = lambda path, device: load_file(path, device="cpu")
        tm.load_file._on_cpu = True
    print(f"Loading MuScriptor ({MUSCRIPTOR_MODEL}) on {DEVICE}...")
    return TranscriptionModel.load_model(
        MUSCRIPTOR_MODEL, device=DEVICE, dtype="bfloat16"
    )


def _load_detector():
    from core.audio_visual_encoder import PEAudioFrame, PEAudioFrameTransform

    print(f"Loading instrument detector ({DETECTOR_MODEL}) on {DEVICE}...")
    model = PEAudioFrame.from_config(DETECTOR_MODEL, pretrained=True)
    return model.to(DEVICE, torch.bfloat16).eval(), PEAudioFrameTransform.from_config(DETECTOR_MODEL)


class _NoVision(torch.nn.Module):
    """Stands in for SAM Audio's vision encoder: without a video only its
    width is read."""

    def __init__(self, dim: int):
        super().__init__()
        self.dim = dim


def _load_isolator():
    """SAM Audio, built so loading fits in RAM.

    SAMAudio.from_pretrained builds the whole model in fp32 (~15 GB for
    large) and then reads the 15 GB checkpoint fully into memory next to it:
    ~30 GB, enough to get the process (or other apps) OOM-killed. Here the
    model is built with bf16 weights and the checkpoint is memory-mapped, so
    it's read from the page cache weight by weight."""
    import json
    from pathlib import Path

    from huggingface_hub import snapshot_download
    from sam_audio import SAMAudio, SAMAudioProcessor
    from sam_audio.model.config import SAMAudioConfig

    print(f"Loading instrument isolator ({ISOLATOR_MODEL}) on {DEVICE}...")
    local = Path(snapshot_download(ISOLATOR_MODEL))
    config = json.loads((local / "config.json").read_text())
    # The rerankers (CLAP / judge / ImageBind) and the span predictor pick the
    # best of several candidate separations; one candidate is enough here, and
    # they'd cost memory and more gated downloads.
    config.update(text_ranker=None, visual_ranker=None, span_predictor=None)

    default = torch.get_default_dtype()
    torch.set_default_dtype(torch.bfloat16)
    try:
        model = SAMAudio(SAMAudioConfig(**config))
    finally:
        torch.set_default_dtype(default)
    # Positional tables are computed at build time: redo them in fp32.
    for m in model.modules():
        if hasattr(m, "precompute_freqs_cis") and hasattr(m, "reset_parameters"):
            m.reset_parameters()
    model.audio_codec.float()  # decodes the waveform: keep full precision
    model.vision_encoder = _NoVision(model.vision_encoder.dim)  # video prompts only

    state = torch.load(local / "checkpoint.pt", map_location="cpu", mmap=True, weights_only=True)
    missing, unexpected = torch.nn.Module.load_state_dict(
        model, {k: v for k, v in state.items() if not k.startswith("vision_encoder.")},
        strict=False,
    )
    del state
    # The text encoder (T5) comes from its own pretrained weights.
    missing = [k for k in missing if not k.startswith("text_encoder.")]
    if missing or unexpected:
        raise RuntimeError(f"SAM Audio checkpoint mismatch: {missing[:5]} {unexpected[:5]}")
    return model.to(DEVICE).eval(), SAMAudioProcessor.from_pretrained(str(local))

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
import json
import os
import threading
import time
import urllib.request

import torch

from ..config import DETECTOR_MODELS, ISOLATOR_MODELS, MODELS_DIR
from ..progress import progress

DEVICE = "cuda"

gpu_lock = threading.Lock()


class GpuUnavailable(Exception):
    pass


class NotEnoughGpuMemory(Exception):
    pass


class ModelUnavailable(Exception):
    """A model's weights can't be downloaded (e.g. its license isn't
    accepted on Hugging Face yet)."""

# VRAM each model needs while working (weights + activations), in GB,
# measured on an RTX 5070 Ti with the large models in bfloat16.
WORKING_SET_GB = {
    "detector": 6.0,  # PE-A-Frame large, 30 s windows
    "isolator": 11.0,  # SAM Audio large, one 25 s window at a time
    "muscriptor": 5.0,
    "separator": 3.0,  # Demucs
    "piano": 2.0,
}


# What the app calls each model ({size}: the one chosen).
MODEL_NAMES = {
    "detector": "PE-A-Frame {size} (instrument detector)",
    "isolator": "SAM Audio {size} (instrument isolator)",
    "muscriptor": "MuScriptor {size}",
    "separator": "Demucs",
    "piano": "piano model",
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


def _allocated_gb() -> float:
    """VRAM the server's tensors take now (0 before CUDA starts)."""
    return torch.cuda.memory_allocated() / 1e9 if torch.cuda.is_initialized() else 0.0


class _VramLog:
    """What each model was measured to take, remembered across runs (a
    file next to the models): its weights once loaded, and the server's peak
    while it worked, by model and size ("isolator:large")."""

    def __init__(self, path):
        self.path = path
        try:
            data = json.loads(path.read_text())
        except (OSError, ValueError):
            data = {}
        self.weights: dict[str, float] = data.get("weights", {})
        self.peak: dict[str, float] = data.get("peak", {})

    def record(self, kind: str, key: str, gb: float) -> None:
        if gb < 0.05:  # nothing measured (a stand-in model, or no CUDA)
            return
        getattr(self, kind)[key] = round(gb, 2)
        try:
            self.path.parent.mkdir(parents=True, exist_ok=True)
            self.path.write_text(json.dumps({"weights": self.weights, "peak": self.peak}, indent=1))
        except OSError:
            pass  # only a hint for the app


class _Models:
    def __init__(self):
        self._lock = threading.Lock()
        self._loaded: dict[str, object] = {}
        self._used: dict[str, float] = {}  # name -> last use (monotonic)
        self._idle_timer: threading.Timer | None = None
        self.budget_gb = _budget_gb()
        self.available_gb = lambda: _available_gb()  # tests replace it
        self.isolator_size: str | None = None  # the SAM Audio size loaded
        self.detector_size: str | None = None  # the PE-A-Frame size loaded
        self.muscriptor_size: str | None = None  # the MuScriptor size loaded
        self.vram = _VramLog(MODELS_DIR / "vram.json")
        self._loading: tuple[str, float] | None = None  # model, VRAM before it
        self._active: str | None = None  # the model the current stage uses

    def key(self, name: str) -> str:
        """`name` with its size, if it has one: "isolator:large"."""
        size = getattr(self, f"{name}_size", None)
        return f"{name}:{size}" if size else name

    def label(self, name: str) -> str:
        """What the app calls `name`: "SAM Audio large (instrument isolator)"."""
        size = getattr(self, f"{name}_size", None) or ""
        return " ".join(MODEL_NAMES.get(name, name).format(size=size).split())

    def _get(self, name: str, load):
        with self._lock:
            if name not in self._loaded:
                progress.loading(self.label(name))
                before = _allocated_gb()
                self._loading = (name, before)
                try:
                    self._loaded[name] = load()
                finally:
                    progress.loading(None)
                    self._loading = None
                if torch.cuda.is_initialized():
                    self.vram.record("weights", self.key(name), _allocated_gb() - before)
            self._used[name] = time.monotonic()
            return self._loaded[name]

    def _finish_stage(self) -> None:
        """Remembers the peak VRAM of the stage that just ended."""
        if self._active and torch.cuda.is_initialized():
            self.vram.record("peak", self.key(self._active), torch.cuda.max_memory_allocated() / 1e9)
        self._active = None

    def activity(self) -> dict | None:
        """The model being loaded or working, and its VRAM: while loading,
        how much of its weights are in (of what it took last time); while
        working, the server's VRAM (of its peak last time, or the estimate).
        None when idle."""
        if not torch.cuda.is_initialized():
            return None
        if loading := self._loading:
            name, before = loading
            return {
                "name": self.label(name),
                "loading": True,
                "gb": round(max(_allocated_gb() - before, 0.0), 2),
                "expected_gb": self.vram.weights.get(self.key(name)),
            }
        if name := self._active:
            return {
                "name": self.label(name),
                "loading": False,
                "gb": round(_allocated_gb(), 2),
                "expected_gb": self.vram.peak.get(self.key(name), WORKING_SET_GB.get(name)),
            }
        return None

    def loaded_labels(self) -> list[str]:
        """The loaded models with their sizes and weights, for the app."""
        out = []
        for name in list(self._loaded):
            gb = self.vram.weights.get(self.key(name))
            out.append(f"{self.label(name)} · {gb:.1f}G" if gb else self.label(name))
        return out

    def unload_all(self) -> list[str]:
        """Frees the VRAM of every model; returns which were loaded."""
        with self._lock:
            names = list(self._loaded)
            self._loaded.clear()
        gc.collect()
        free_cache()
        if names:
            print(f"Unloaded {', '.join(names)}")
        return names

    def unload_when_idle(self, after_s: float = UNLOAD_AFTER_S) -> None:
        """Unloads everything after `after_s` without a request (a new
        request in the meantime takes the GPU lock first and wins). Called
        when a request ends."""
        self._finish_stage()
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
        self._finish_stage()
        self._active = names[0]
        if torch.cuda.is_initialized():
            torch.cuda.reset_peak_memory_stats()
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
                del self._loaded[victim]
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

    def loaded(self) -> list[str]:
        return list(self._loaded)

    def piano(self):
        """ByteDance high-resolution piano transcription (2020)."""
        return self._get("piano", _load_piano)

    def separator(self):
        """Demucs htdemucs_6s: six fixed stems."""
        return self._get("separator", _load_separator)

    def muscriptor(self, size: str = "large"):
        """MuScriptor (Kyutai/Mirelo 2026): multi-instrument transcription."""
        self._keep_size("muscriptor", size)
        return self._get("muscriptor", lambda: _load_muscriptor(size))

    def detector(self, size: str = "large"):
        """PE-A-Frame (Meta 2025): (model, transform), audio frames vs. text.
        One size is kept loaded: asking for another replaces it."""
        self._keep_size("detector", size)
        return self._get("detector", lambda: _load_detector(DETECTOR_MODELS[size]))

    def _keep_size(self, name: str, size: str) -> None:
        """Drops `name` if another size of it is loaded."""
        attr = f"{name}_size"
        with self._lock:
            if getattr(self, attr) != size and self._loaded.pop(name, None) is not None:
                gc.collect()
                free_cache()
            setattr(self, attr, size)

    def isolator(self, size: str = "large"):
        """SAM Audio (Meta 2025): (model, processor), text-prompted separation.
        One size is kept loaded: asking for another replaces it."""
        self._keep_size("isolator", size)
        return self._get("isolator", lambda: _load_isolator(ISOLATOR_MODELS[size]))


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
        "models": models.loaded_labels(),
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


def _load_muscriptor(size: str):
    import muscriptor.transcription_model as tm
    from muscriptor import TranscriptionModel

    # The loader reads the fp32 weights straight onto the GPU next to the
    # model, briefly needing ~2x the VRAM. Read them on the CPU.
    if not getattr(tm.load_file, "_on_cpu", False):
        load_file = tm.load_file
        tm.load_file = lambda path, device: load_file(path, device="cpu")
        tm.load_file._on_cpu = True
    from muscriptor.utils.download import ModelDownloadError

    print(f"Loading MuScriptor ({size}) on {DEVICE}...")
    try:
        return TranscriptionModel.load_model(size, device=DEVICE, dtype="bfloat16")
    except ModelDownloadError as e:
        raise ModelUnavailable(
            f"MuScriptor {size} can't be downloaded: accept its license at "
            f"https://huggingface.co/MuScriptor/muscriptor-{size} (logged in as the "
            "account this server uses), then retry."
        ) from e


def _load_detector(name: str):
    from core.audio_visual_encoder import PEAudioFrame, PEAudioFrameTransform

    print(f"Loading instrument detector ({name}) on {DEVICE}...")
    model = PEAudioFrame.from_config(name, pretrained=True)
    return model.to(DEVICE, torch.bfloat16).eval(), PEAudioFrameTransform.from_config(name)


class _NoVision(torch.nn.Module):
    """Stands in for SAM Audio's vision encoder: without a video only its
    width is read."""

    def __init__(self, dim: int):
        super().__init__()
        self.dim = dim


def _load_isolator(repo: str):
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

    print(f"Loading instrument isolator ({repo}) on {DEVICE}...")
    local = Path(snapshot_download(repo))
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

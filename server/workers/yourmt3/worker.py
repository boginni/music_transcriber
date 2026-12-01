"""YourMT3+ (Chang et al. 2024, YPTF.MoE+Multi) as a long-lived subprocess of
the server (see transcriber/audio/yourmt3.py), in its own environment.

Code and weights come from the authors' Hugging Face Space (downloaded on
first start into <models dir>/yourmt3). Protocol, one JSON object per line:

  stdout <- {"ready": true}                         once loaded
  stdin  -> {"wav": "/path.wav"}                    any rate, mono or stereo
  stdout <- {"progress": 0.4}                       while transcribing
  stdout <- {"notes": [{drum, program, pitch, onset, offset}, ...]}
         or {"error": "..."}

Everything else the model code prints goes to stderr (the server's log).
"""

import json
import os
import sys
from pathlib import Path

SPACE = "mimbres/YourMT3"
CHECKPOINT_DIR = "mc13_256_g4_all_v7_mt3f_sqr_rms_moe_wf4_n8k2_silu_rope_rp_b36_nops"
ARGS = [
    f"{CHECKPOINT_DIR}@last.ckpt", "-p", "2024", "-tk", "mc13_full_plus_256",
    "-dec", "multi-t5", "-nl", "26", "-enc", "perceiver-tf", "-sqr", "1",
    "-ff", "moe", "-wf", "4", "-nmoe", "8", "-kmoe", "2", "-act", "silu",
    "-epe", "rope", "-rp", "1", "-ac", "spec", "-hop", "300", "-atc", "1",
    "-pr", "16",
]
SEGMENTS_PER_STEP = 16  # ~33 s of audio between progress reports

_out = sys.stdout
sys.stdout = sys.stderr  # the model code prints its whole config


def send(**msg) -> None:
    _out.write(json.dumps(msg) + "\n")
    _out.flush()


def download(home: Path) -> Path:
    from huggingface_hub import snapshot_download

    return Path(
        snapshot_download(
            SPACE,
            repo_type="space",
            local_dir=home,
            allow_patterns=[
                "model_helper.py",
                "amt/src/**",
                f"amt/logs/2024/{CHECKPOINT_DIR}/checkpoints/last.ckpt",
            ],
        )
    )


def load(home: Path):
    os.environ.setdefault("WANDB_MODE", "disabled")
    os.chdir(home)  # the model code finds its checkpoint under ./amt/logs
    sys.path[:0] = [str(home), str(home / "amt" / "src")]
    import torch
    from model_helper import load_model_checkpoint

    torch.set_float32_matmul_precision("high")
    return load_model_checkpoint(args=ARGS, device="cpu").to("cuda").eval()


def transcribe(model, path: str) -> list[dict]:
    import soundfile as sf
    import torch
    import torchaudio
    from utils.audio import slice_padded_array
    from utils.event2note import merge_zipped_note_events_and_ties_to_notes
    from utils.note2event import mix_notes

    data, sr = sf.read(path, dtype="float32", always_2d=True)
    audio = torch.from_numpy(data.mean(1)).unsqueeze(0)
    audio = torchaudio.functional.resample(audio, sr, model.audio_cfg["sample_rate"])
    frames = model.audio_cfg["input_frames"]
    segs = slice_padded_array(audio, frames, frames)
    segs = torch.from_numpy(segs.astype("float32")).cuda().unsqueeze(1)

    tokens = []
    with torch.inference_mode(), torch.autocast("cuda", dtype=torch.float16):
        for i in range(0, segs.shape[0], SEGMENTS_PER_STEP):
            batch, _ = model.inference_file(bsz=8, audio_segments=segs[i : i + SEGMENTS_PER_STEP])
            tokens += batch
            send(progress=round(min(i + SEGMENTS_PER_STEP, segs.shape[0]) / segs.shape[0], 3))

    starts = [frames * i / model.audio_cfg["sample_rate"] for i in range(segs.shape[0])]
    channels = []
    for ch in range(model.task_manager.num_decoding_channels):
        zipped, _, _ = model.task_manager.detokenize_list_batches(
            [arr[:, ch, :] for arr in tokens], starts, return_events=True
        )
        notes, _ = merge_zipped_note_events_and_ties_to_notes(zipped)
        channels.append(notes)
    inverse = model.midi_output_inverse_vocab
    return [
        {
            "drum": bool(n.is_drum),
            "program": int(n.program if n.is_drum else inverse.get(n.program, [n.program])[0]),
            "pitch": int(n.pitch),
            "onset": round(float(n.onset), 3),
            "offset": round(float(n.offset), 3),
        }
        for n in mix_notes(channels)
    ]


def main() -> None:
    home = download(Path(sys.argv[1]))
    model = load(home)
    send(ready=True)
    for line in sys.stdin:
        if not line.strip():
            continue
        try:
            send(notes=transcribe(model, json.loads(line)["wav"]))
        except Exception as e:  # noqa: BLE001 - reported to the server
            send(error=f"{type(e).__name__}: {e}")


if __name__ == "__main__":
    main()

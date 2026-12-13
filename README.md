# Music Transcriber

Turns a recording into sheet music you can play back, check by ear and clean up. All the
AI runs locally on your own NVIDIA GPU: no account, no subscription, nothing uploaded.

It has two parts:

- **`server/`**: a Python server that runs the AI models (instrument detection,
  isolation, transcription) and turns the notes into a score.
- **The Flutter app** (this folder): pick a recording, choose the part to transcribe,
  then read the sheet, play it back with synthesized instruments (slowed down if you
  want), mute parts, and run clean-up steps with an undoable history.

> **Built and tested only on Linux** (Ubuntu 26.04, RTX 5070 Ti 16 GB, 32 GB RAM).
> Other platforms will need changes; see [Other platforms](#other-platforms).

## What you need

**Hardware**

- An NVIDIA GPU with **16 GB of VRAM**. Everything runs in VRAM: there's no CPU
  fallback. When the models don't fit in the free VRAM (games and browsers use it too),
  the server refuses and says how much it needs. Raw-mix transcription alone needs about
  5 GB; isolating instruments needs about 11 GB.
- An NVIDIA driver that supports **CUDA 12.8** (the server installs PyTorch's cu128 builds).
- **About 35 GB of disk**: roughly 9 GB for the Python environment and 26 GB of model
  weights, downloaded on first use into `~/.cache/huggingface`.

**Software**ad

- [uv](https://docs.astral.sh/uv/) runs the server. It installs Python 3.12 and every
  Python package itself, so you don't need a system Python setup.
- [Flutter](https://docs.flutter.dev/get-started/install/linux) (stable, Dart 3.11+)
  with its Linux desktop requirements: `clang cmake ninja-build pkg-config libgtk-3-dev`.
- **PipeWire** (`pw-play`) plays the audio. It's the default sound server on current
  Ubuntu and Fedora.
- Optional: `ffmpeg`. MP3, WAV, FLAC and OGG decode without it; formats like M4A/AAC
  may need it.

**Model licenses: accept them before the first run**

Some of the models are gated on Hugging Face. Log in with a free account, open each page
below and accept its terms. Then sign in from the terminal (`uvx hf auth login`) so the
server can download the weights.

| Model | Used for | License |
|---|---|---|
| [MuScriptor large](https://huggingface.co/MuScriptor/muscriptor-large) | transcription (audio → notes, every instrument labelled) | **CC BY-NC 4.0: non-commercial use only** |
| [SAM Audio large](https://huggingface.co/facebook/sam-audio-large) | isolating one instrument from the mix | SAM license (read it on the model page) |
| [PE-A-Frame large](https://huggingface.co/facebook/pe-a-frame-large) | detecting which instruments play | see the model page |
| Demucs htdemucs_6s, beat-this, ByteDance piano model | fixed stems, tempo and beats, piano-only mode | downloaded automatically |

This repository contains **no model weights**; they download on first use. Because
MuScriptor is non-commercial, so is anything you make that depends on it. Check each
license yourself before redistributing anything.

## Running it

1. Start the server, in one terminal:

   ```bash
   cd server
   uv run uvicorn transcriber.api:app --port 8765
   ```

   The first start creates the environment (several GB, a few minutes). Each model
   downloads the first time a transcription needs it, so the first run of each mode is
   slow.

2. Start the app, in another terminal. It needs the shared `music_lib` and
   `feature_support_lib` repos cloned next to this one (`../music_lib`,
   `../feature_support_lib`):

   ```bash
   flutter pub get
   flutter run -d linux
   ```

   The app looks for the server at `http://127.0.0.1:8765`. For a server elsewhere,
   use `flutter run -d linux --dart-define=TRANSCRIBER_URL=http://host:8765`.

   Instead of step 1, you can start the server from the app: use **Start server** at
   the top of the projects screen. A server started there can be restarted and stopped
   from the same place. It stops when the app closes, even if the app crashes.
   - The app runs `uv run uvicorn` in the `server` folder of the directory it was
     started from. For another folder, set `TRANSCRIBER_SERVER_DIR`.
   - A server started in a terminal shows as running, but it can only be stopped from
     that terminal.

3. In the app, click **New transcription** and pick a recording. Then:
   1. Select the part you want.
   2. Either **Analyze** it, so the app suggests a mode and instruments, or press
      **Transcribe raw** to skip the analysis.
   3. Confirm, and wait.

   Finished transcriptions are kept in `server/output/` and listed in the app's library.

## Tips (read these first)

- **Work on short clips.** Pick 30 s to 1 min of the part you care about, not the whole
  song. A minute transcribes in seconds to a few minutes; a 6-minute song with isolated
  instruments can take much longer, and the results don't get better.
- **The analysis can be wrong.** The suggested mode (raw mix, Demucs stems, or each
  instrument isolated) is a heuristic based on the detected style. Trust your ears over
  it. Roughly:
  - Electronic and dense pop usually work best with **Transcribe raw** and the right
    instruments named.
  - Orchestral music and a solo instrument over a band usually work best with **each
    instrument isolated**.
- **The instrument suggestions can be wrong too.** The detector over-hears in dense
  mixes: one electronic song came out as 22 instruments. Untick what isn't there, and add
  what's missing. Naming the right instruments matters more than any other setting.
- **Expect to edit.** The result is a starting point that sounds like the song, not a
  finished score. Listen part by part, mute what's wrong, slow it down, and use the
  clean-up steps (merge re-struck notes, remove doubled notes). Every step is a version
  you can undo or restore from **History**.
- **Fast mode** is about 3× faster but finds fewer notes and mislabels instruments. Use
  it only for a quick preview.
- Models stay in VRAM for a minute after a run, then unload. The eject button next to the
  GPU meter frees them at once.

## Other platforms

Everything was made and tested on Linux. What will need changing elsewhere:

- **Server on macOS:** not possible as-is. The models run on CUDA only, and there's no
  MPS/CPU path.
- **Server on Windows:** probably works under WSL2 with the NVIDIA driver; it's untested
  natively. `pyproject.toml` limits dependency resolution to Linux.
- **App audio:** playback shells out to PipeWire's `pw-play`
  (`lib/src/external/datasources/audio_output_datasource.dart`). macOS and Windows need
  another audio output there.
- **Android/iOS:** the platform folders exist but were never run. The app would need the
  server's address on your network, and Android release builds need the `INTERNET`
  permission.

**Tip:** if you hit a problem, ask your coding agent (Claude Code, Cursor, …) to read
this file and `server/README.md` and look at it with you. The code is commented with
the reasons behind most decisions, and the server README maps every module.

## Development

```bash
flutter test                          # app
flutter analyze
cd server && uv run pytest            # server (no GPU or models needed: the AI is faked)
cd server && uvx ruff check .
```

`server/README.md` covers the server: its layout, API endpoints, options and VRAM
settings (`MUSCRIPTOR_MODEL`, `ISOLATOR_MODEL`, `VRAM_BUDGET_GB`, `UNLOAD_AFTER_S`).

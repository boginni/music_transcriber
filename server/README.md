# Transcriber server (proof of concept)

Local server that turns a recording into sheet music on your GPU. It sends the app what
is written (bars, notes, ties, clefs) and the notes to play; the app draws the sheet and
synthesizes the instruments itself.

```bash
cd server
uv run uvicorn transcriber.api:app --port 8765   # first run downloads the models
uv run pytest                                    # API contract, jobs, pipeline logic (no GPU)
uvx ruff check .                                 # lint
```

Then run the Flutter app (`flutter run -d linux`) and pick a recording.
Every transcription is kept in `server/output/<job id>/` as a reopenable job: the app's
library lists them (`GET /jobs`), reopens them instantly (`GET /jobs/{id}`), re-transcribes
them with other options without re-uploading (`POST /jobs/{id}/transcribe`) and deletes
them (`DELETE /jobs/{id}`). See `transcriber/api.py` for every endpoint.

The app transcribes a part of a recording, not necessarily all of it: `POST /recordings`
uploads and decodes it into a draft (seconds, no AI) and returns its waveform; the user
selects and previews the part, then `POST /drafts/{id}/transcribe` (with `start`/`end` in
seconds) makes that part a job. A minute transcribes far faster than a whole song.

"Each instrument isolated" adds a step, because isolating is the slow part (SAM Audio:
about a fifth of the part's length per instrument): `POST /drafts/{id}/detect` finds the
instruments in the part (seconds), the app lets the user tick which to isolate, with a
time estimate, and only those are isolated and transcribed. The detector over-hears in
dense mixes (an electronic song came out as 22 instruments), so the user's choice matters.

`WS /ws/status` pushes the GPU's memory and load and the running task's progress every half
second: its step, the model being loaded if any, and separate progress for isolating and
for transcribing. The app shows them in its app bar and progress screen.

Models stay in VRAM between requests and are unloaded after a minute idle
(`UNLOAD_AFTER_S`, -1 to keep them), or at once with `POST /gpu/unload` (the app's eject
button next to the GPU meter).

## Layout (`transcriber/`)

Layers, outside in (each only calls the ones below it):

| Module | Role | Flutter analogy |
|---|---|---|
| `api.py` | HTTP: parses form fields, maps errors to status codes; no logic | page / route |
| `service.py` | the use cases: transcribe, rescore, reopen, change instrument, delete | controller |
| `jobs.py` | `Job` (typed job state) and `JobStore` (the job folders on disk) | repository + model |
| `sheet.py` | a job's notes → the sheet JSON the app parses, plus exports | mapper |
| `audio/` | the AI pipeline: recording → notes per part | datasources |
| `notation/` | notes → staves (music21) → JSON / MusicXML / MIDI | |

The pipeline (`audio/`):

| Module | What | Models |
|---|---|---|
| `pipeline.py` | runs one transcription in the chosen separation mode; drops near-empty and doubled parts | |
| `models.py` | every model, loaded on first use and kept in VRAM while it fits (unloaded least recently used first); one request on the GPU at a time; refuses when VRAM is short | |
| `timing.py` | tempo, meter, downbeats | **beat-this** |
| `stems.py` | `separation=stems`: six fixed stems | **Demucs** htdemucs_6s |
| `instruments.py` | `separation=instruments`: which instruments play, then each one cut out of the mix | **PE-A-Frame** (Meta 2025) detects, **SAM Audio** (Meta 2025) isolates |
| `cleanup.py` | after transcribing: merges re-struck notes that have no new attack in the audio; finds notes two parts double (hidden from the smaller part on the sheet, an option) | |
| `engines.py` | audio → notes | **MuScriptor** (Kyutai/Mirelo 2026), **YourMT3+** (2024) or the **ByteDance piano model** (2020) |
| `yourmt3.py` | runs YourMT3+ in its own environment (`workers/yourmt3`, it pins older transformers/numpy) as a subprocess; maps its 13 broad classes to instrument labels, preferring the ones named | **YourMT3+** |

Options per transcription: `engine` (`muscriptor` | `yourmt3` | `piano`), `separation` (`none`: the raw
recording; `stems`: Demucs' stems; `instruments`: detect → isolate → transcribe each, told
which instrument it is), `instruments=a,b` (name the instruments instead of detecting
them), `fast` (MuScriptor: batch chunks, ~2.5x faster, slightly worse at chunk
boundaries). Notes are saved per job, so `POST /jobs/{id}/score` rebuilds the sheet with
other parts / simplify in seconds.

`progress.py` tracks the running task's steps for `/ws/status`.

The tests replace the AI pipeline with a fake (`tests/conftest.py`), so they run in about a
second and pin the JSON the app's models parse.

## Requirements

- NVIDIA GPU. Everything runs in VRAM: there's no CPU fallback and nothing is offloaded
  to system RAM. When a step's models don't fit in the VRAM that's free (games and
  browsers use it too), the request fails with 503 and says how much is needed.
- MuScriptor large needs ~5 GB while working. `MUSCRIPTOR_MODEL=small|medium|large`
  (default `large`).
- YourMT3 needs ~1-2 GB. Its first use creates `workers/yourmt3/.venv` and downloads its
  code and weights (~560 MB) from the authors' Hugging Face Space into `models/yourmt3`;
  to do that ahead of time: `uv sync --project workers/yourmt3`. Check its license before
  redistributing (the Space says Apache-2.0, the GitHub repo GPL-3.0).
- `separation=instruments` adds PE-A-Frame (~6 GB while detecting) and SAM Audio large
  (~11 GB while isolating). They don't fit on a 16 GB card together with MuScriptor, so
  each step unloads what it doesn't need (reloading takes 10-30 s).
  `ISOLATOR_MODEL=facebook/sam-audio-base|small` for less VRAM. `VRAM_BUDGET_GB` caps
  what the server plans to use.
- Gated on Hugging Face (accept the license on the model page, then `uvx hf auth login`):
  MuScriptor (CC BY-NC 4.0, non-commercial) and SAM Audio (SAM license).
- `TRANSCRIBER_OUTPUT` moves the job folders (default `server/output`).
- The app plays audio through PipeWire's `pw-play`.

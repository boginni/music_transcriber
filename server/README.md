# Transcriber server (proof of concept)

Local server that turns a recording into sheet music on your GPU. It sends the app what
is written (bars, notes, ties, clefs) and the notes to play; the app draws the sheet and
synthesizes the instruments itself.

```bash
cd server
uv run uvicorn server:app --port 8765   # first run downloads the models
```

Then run the Flutter app (`flutter run -d linux`) and pick a recording.
Results (MIDI, MusicXML, audio stems) land in `server/output/<job id>/`.
Every transcription is kept there as a reopenable job (`job.json` = notes + settings,
`sheet.json` = last sheet): the app's library lists them (`GET /jobs`), reopens them
instantly (`GET /jobs/{id}`), re-transcribes them with other options without re-uploading
(`POST /jobs/{id}/transcribe`) and deletes them (`DELETE /jobs/{id}`).

## Pipeline (`pipeline/`)

| Stage | What | Models / tools |
|---|---|---|
| `engines.py` | recording → notes; tempo, meter, downbeats | **MuScriptor** (Kyutai/Mirelo 2026, multi-instrument) or the **ByteDance piano model** (2020); optional **Demucs** separation first; **beat-this** beat tracking |
| `score.py` | notes → one staff per part, quantized on the beat grid | music21 |
| `notation.py` | staves → JSON the app engraves (bars, notes, rests, ties, accidentals) and per-part play events; MusicXML / MIDI for export | music21, mido |

Options per transcription: `engine` (`muscriptor` | `piano`), `separate` (Demucs first, or
raw recording), `fast` (MuScriptor: batch chunks, ~2.5x faster, slightly worse at chunk
boundaries). Notes are saved per job, so `POST /jobs/{id}/score` rebuilds the sheet with
other parts / simplify in seconds.

## Requirements

- NVIDIA GPU recommended. MuScriptor large uses ~3-5 GB VRAM in bfloat16.
  `MUSCRIPTOR_MODEL=small|medium|large` (default `large`).
- MuScriptor weights are gated on Hugging Face (CC BY-NC 4.0, non-commercial):
  accept the license on the model page, then `uvx hf auth login`.
- The app plays audio through PipeWire's `pw-play`.

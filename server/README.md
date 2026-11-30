# Transcriber server (proof of concept)

Local server that turns an MP3 into piano sheet music on your GPU.

Pipeline: audio → ByteDance piano transcription model (PyTorch, CUDA) → note events →
tempo-based quantization + two-staff split (music21) → MusicXML → PNG pages (verovio).

```bash
cd server
uv run uvicorn server:app --port 8765   # first run downloads torch + a ~165 MB model
```

Then run the Flutter app (`flutter run -d linux`) and pick an MP3.
Results (MIDI, MusicXML, PNG pages) land in `server/output/<job id>/`.

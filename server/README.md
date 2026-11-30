# Transcriber server (proof of concept)

Local server that turns an MP3 into piano sheet music on your GPU.

Pipeline: audio → Demucs `htdemucs_6s` isolates one stem (piano, vocals, guitar, bass,
other, or everything except drums) → ByteDance piano transcription model (PyTorch, CUDA) →
note events → tempo-based quantization + two-staff split + optional "simplify"
(thin chords, drop tiny notes) + detected key signature (music21) → MusicXML → PNG pages (verovio).

```bash
cd server
uv run uvicorn server:app --port 8765   # first run downloads torch + models
```

Playback: each instrument's transcribed part is rendered to audio with FluidSynth and a
General MIDI SoundFont (default `/usr/share/sounds/sf2/FluidR3_GM.sf2`, override with the
`SOUNDFONT` env var). The app mixes the tracks itself and plays them through PipeWire's
`pw-play`, so `fluidsynth` and `pw-play` must be installed (both are on stock Ubuntu desktops
with `fluid-soundfont-gm`).

Then run the Flutter app (`flutter run -d linux`) and pick an MP3.
Results (MIDI, MusicXML, PNG pages) land in `server/output/<job id>/`.

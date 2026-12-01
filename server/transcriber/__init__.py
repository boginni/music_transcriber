"""Recording -> sheet music, on a local GPU.

Layers, outside in:
  api.py        HTTP: parses requests, maps errors to status codes. No logic.
  service.py    the use cases (transcribe, rescore, reopen, ...): ties the
                pipeline, the job store and the sheet builder together.
  jobs.py       saved transcriptions on disk (Job + JobStore).
  sheet.py      a job's notes -> the sheet the app draws and plays.
  audio/        the AI pipeline: recording -> notes per part.
  notation/     notes -> staves (music21) -> JSON / MusicXML / MIDI.
"""

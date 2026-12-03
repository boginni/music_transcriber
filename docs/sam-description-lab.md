# SAM description lab

## Why

SAM Audio, the isolator, cuts out whatever matches a text description. Each
instrument currently gets one fixed description (`PROMPTS` in
`server/transcriber/audio/instruments.py`).

On VACANT INTERFERENCE, isolated with labels "own" (job `b3602aa3dd35`, a
43.9 s clip), "distorted electric guitar" did not extract the guitar:

- **The guitar cut is a copy of the bass cut.** The waveform correlation is
  0.988 and both are at −18.6 dB. 303 of its 446 notes have the same pitch
  and start as a bass note, and its 10th-percentile pitch is MIDI 28 (E1),
  which is bass range.
- **The distortion's crunch landed in the violin and organ cuts.** Between
  them they hold 37–60 % of the mix's energy from 250 Hz to 4 kHz. That is
  why muting the violin takes the metal sound with it.

The question is whether better descriptions can fix this. That means
instrument wordings ("palm-muted distorted guitar riff") and also role-based
wordings ("the lead melody", "the rhythm accompaniment").

## Plan

### 1. Lab module (UI first)

This is a new page in the app plus a `/lab` API on the server. It is
separate from projects and transcriptions.

- **Experiment:**
  - a clip of a project's recording (project, start, end);
  - the SAM size;
  - a list of descriptions, one cut per description.
- **Run:**
  - extracts the pending cuts in one GPU task, with progress and cancel,
    like other tasks;
  - saves each cut as a WAV;
  - measures each cut:
    - its level relative to the clip;
    - its share of the clip's energy in four bands (40–250 Hz, 250 Hz–1 kHz,
      1–4 kHz, 4–10 kHz);
    - which other cut it most resembles (waveform correlation). This catches
      copies, like guitar ≈ bass.
- **Listening:**
  - every cut and the original clip load together, time-aligned;
  - **solo** switches which one you hear without losing the position, for
    instant A/B comparison.
- **Rating:**
  - 1–5 stars and free-text notes per cut, saved on the server;
  - you can add descriptions to an experiment and run only the new ones.
- **Presets:** quick-add lists of descriptions (guitar wordings, roles,
  violin).

### 1b. Cuts of cuts (added after the first tries)

Drums leak into the guitar cuts: SAM cuts from the full mix, drum kit
included. The cuts are now a tree.

- **Sources:** each cut is made from the original clip or from another cut.
- **Operations:**
  - a SAM description;
  - **Remove drums**: the source minus Demucs' (htdemucs_6s) drums stem.
- **Example chain:** original → without drums → "metal guitar" → ...
- **Comparison:** every version stays the same length and time-aligned with
  the original, so you can always compare any step against it (1 original :
  n versions).
- **Deleting** a cut deletes what was made from it.

If drumless sources prove better, "Remove drums before isolating" becomes an
option in transcription.

### 2. First run (after testing the UI)

On a 60 s clip of VACANT INTERFERENCE, with SAM large, try these
descriptions. The first one is the baseline.

- **Guitar:** distorted electric guitar · heavy metal rhythm guitar ·
  palm-muted distorted guitar riff · distorted guitar power chords · electric
  guitar through a high-gain amplifier · metal guitar
- **Roles:** the lead melody · the main melody instrument · the rhythm
  accompaniment · the rhythm section · the background chords
- **Violin:** violin · solo violin melody · bowed string instrument
- **Reference:** electric bass

You rate each cut; the metrics back up the ratings.

### 3. Only if wordings matter: free-text tracks in transcription

- Each track to isolate gets two choices: "SAM cuts out" (free text) and
  "Transcribe as" (an instrument from MuScriptor's fixed list, or no label).
- Parts get their own ids, so two guitars can be separate parts.
- The description is saved with the transcription.
- The winning wordings become the defaults, plus a "Melody + rhythm" preset
  if role-based wordings work.

### 4. Optional

Score a custom description against a clip with PE-A-Frame before spending an
isolation run on it.

## Notes

- Experiments are saved in `server/output/lab/`. That folder is gitignored,
  so the copyrighted audio stays out of the repo.
- With the model loaded, each description takes about 15 s of GPU time on a
  60 s clip.

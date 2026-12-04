# Queen's Game, 0–40.16 s: four methods against two outside transcriptions

The first 40.16 s of each transcription, as MIDI:
- **References:** `songscription.mid` and `pianolyze.mid`, clipped from `docs/`.
- **Our jobs:** `raw_mix`, `demucs_stems`, `sam_6_with_voice_drums` and
  `sam_5_with_timpani`, written from each job's transcribed notes (version 1, no
  clean-up steps run). These are unquantized, not the sheet's `score.mid`.

Re-run from `server/` with `uv run python ../docs/queens-game-40s/compare.py ../docs/queens-game-40s`.
The script also writes `scores.json` and `note_counts.json`.

**Neither reference is ground truth.** Both are other programs' transcriptions, so every
score below measures agreement, not accuracy. Songscription and Pianolyze agree with each
other at F1 0.74; read the other numbers against that.

## How the scores work

- **Match:** same pitch, with onsets within 50 ms.
- **Pitched notes:** the parts are merged, so instrument labels don't count. Drums are
  scored separately, onsets only.
- **Columns:**
  - **P** (precision): the share of our notes that the reference also has.
  - **R** (recall): the share of the reference's notes that we have.
  - **F1@100ms:** the same match with a looser 100 ms onset window.
  - **any octave:** a note in the wrong octave still counts.

## Against Songscription (497 pitched notes)

| Method | Notes | P | R | F1 | F1@100ms | F1 any octave | Drums F1 |
|---|---|---|---|---|---|---|---|
| *Pianolyze, for scale* | 463 | 0.76 | 0.71 | 0.74 | 0.75 | 0.75 | – |
| Raw mix | 329 | **0.93** | 0.61 | **0.74** | 0.76 | 0.76 | 0.29 |
| Demucs stems | 567 | 0.53 | 0.61 | 0.57 | 0.58 | 0.64 | 0.34 |
| SAM, 6 parts (voice, drums) | 571 | 0.42 | 0.48 | 0.45 | 0.46 | 0.49 | **0.64** |
| SAM, 5 parts (timpani) | 656 | 0.36 | 0.47 | 0.41 | 0.41 | 0.44 | – |

**Recall per Songscription part:** how much of each part we found, with our parts merged.

| Method | Piano (46) | Bass (74) | Synth strings (23) | Voice (7) | Synth lead (300) | Synth pad (47) |
|---|---|---|---|---|---|---|
| Raw mix | 0.50 | 0.97 | 0.26 | 0.00 | 0.91 | 0.23 |
| Demucs stems | 0.39 | 0.77 | 0.22 | 0.00 | 0.89 | 0.17 |
| SAM, 6 parts | 0.50 | 0.93 | 0.30 | 0.71 | **0.43** | 0.45 |
| SAM, 5 parts | 0.48 | 0.95 | 0.26 | 0.29 | 0.44 | 0.32 |

**Against Pianolyze** the ranking is the same: raw 0.71, stems 0.59, SAM 0.35 and 0.33.

## Findings

1. **Raw mix agrees best, with the fewest extra notes.**
   - 93% of its notes are also in Songscription's transcription.
   - It matches Songscription as closely as Pianolyze does.
   - It isn't a usable score, though: with no instruments named, all 329 notes landed
     in one part labelled "electric bass".
2. **Songscription's MIDI tracks carry MuScriptor's own label names** (`synth_lead`,
   `acoustic_piano`, `clean_electric_guitar`).
   - It probably uses MuScriptor or a model with the same vocabulary. That would explain
     why our raw MuScriptor run agrees with it best.
   - So Songscription isn't an independent reference: "closer to Songscription" can mean
     closer to MuScriptor on the full mix.
3. **SAM isolation is the weakest here, for two reasons.**
   - **The main instrument was never asked for.** Songscription's largest part is a synth
     lead (300 of 497 notes). Neither SAM run had a synth-lead part: detection suggested
     flutes and synth pad instead, and only 43% of the lead was found. This is a
     detection problem, not a separation one.
   - **The same notes come out in several parts.** About 40% of the SAM runs' notes repeat
     in another part (571 notes, 335 distinct). The "remove doubled" clean-up step hasn't
     been run on these jobs.
4. **SAM still has strengths.** It found the most voice (0.71) and synth pad (0.45), and
   its drum cut is clearly the best (F1 0.64 against 0.29–0.34).
5. **Bug: notes after the end of the audio.** The timpani part has 81 notes between
   40.16 s and 45 s, though every cut is 40.16 s long. MuScriptor seems to hallucinate in
   the padding of its last 5 s chunk. They're excluded from the scores above.

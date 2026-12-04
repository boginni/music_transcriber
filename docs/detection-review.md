# Detection review: where it stands, and what to ask next

A snapshot (2026-12-03) of how a recording becomes notes today, what has been measured,
and open questions for improving it toward what commercial services such as
Songscription deliver. Songscription is a point of comparison, not a template
(see `vision.md`). Code paths are in `server/transcriber/`.

**Constraints any idea has to fit:**
- Everything runs locally on one NVIDIA GPU (developed on an RTX 5070 Ti, 16 GB).
  Nothing leaves the machine.
- Existing models are used, combined and steered. Training from scratch is out of
  scope; fine-tuning is open to discussion.
- Measure before keeping. The ear-verified violin parts of *Reanimate* and *VACANT
  INTERFERENCE* must never get worse.

## The pipeline today

### 1. Timing (`audio/timing.py`)
- **beat-this** (ships with MuScriptor) finds beats and downbeats on the full mix.
  librosa is the fallback.
- **One tempo for the whole clip:** taken from the most common beat interval, then
  refined over the whole song so it doesn't drift. A flag marks the clip unsteady when
  too few beats agree.
- **Meter:** beats per bar over a quarter note (x/4). There is no compound meter (6/8)
  and there are no tempo changes.
- **`lead`:** shifts the music so bar lines fall on the detected downbeats.

### 2. Instruments and style (`audio/instruments.py`)
- **PE-A-Frame** (text-prompted, frame-level audio tagging) scores each of 34
  MuScriptor instrument prompts plus drums, frame by frame, in 30 s windows.
- **Thresholds:**
  - A frame "has" an instrument above probability 0.3.
  - An instrument counts as present at ≥ 8% of the clip, or ≥ 12 s on long songs.
- **Families** (pianos, guitars, basses, bowed strings, synths, saxes, brass, reeds):
  per frame only the best of a family counts, so a solo piano doesn't also show up as
  an electric piano.
- **Suggestions:** up to 5 pitched instruments at ≥ 35% share, plus drums, are
  pre-ticked. The detector over-hears in dense mixes: one electronic song came out as
  22 instruments.
- **Styles** (electronic, rock/pop, jazz, orchestral, solo piano) are scored the same
  way and drive the recommendation:
  - electronic → raw mix with the instruments named;
  - one pitched instrument → raw mix;
  - otherwise → each instrument isolated.
- The analysis is a guide. The user ticks the instruments, and can add their own
  parts with any text description (see 3).

### 3. Separation: three modes
- **Raw:** MuScriptor hears the whole mix and is told which instruments to expect.
- **Demucs stems:** 6 fixed stems (vocals, drums, bass, guitar, piano, other). Each
  stem is transcribed without labels.
- **Each instrument isolated:**
  - **SAM Audio** (text-to-sound separation; large, base or small) cuts out each
    chosen instrument from a text description. It works in 25 s windows with 2 s
    crossfaded overlaps. It is a general sound separator, not a music model.
  - **Presets** send a fixed prompt ("electric bass guitar"). **Own parts** send the
    user's words, plus "transcribe as" (a MuScriptor label, or any instrument).
  - **Auto-detected cuts** (no user choice) are checked: the detector re-scores the
    cut alone, and a cut that sounds more like another instrument is dropped.
  - **Cuts below 6%** of the mix's loudness count as bleed and are skipped.
- **Chained isolation** (remove the drums first, then cut the piano from what's left)
  exists only in the lab (`lab.py`, `docs/sam-description-lab.md`). It hasn't been
  promoted to transcriptions.

### 4. Notes (`audio/engines.py`, `audio/pipeline.py`)
- **MuScriptor** (MT3-style token model; large, medium or small) transcribes in 5 s
  chunks.
  - "Fast" mode batches 4 chunks: about 2.5× faster, slightly worse at chunk edges.
  - Output is notes with onset and offset per instrument label. There is no velocity
    and no pedal.
- **What MuScriptor is told about an isolated cut** (per part):
  - **all** (default): every chosen instrument. Notes labelled as another instrument
    are leaks, and are dropped only when that instrument's cut is louder at that pitch
    (`own_notes`, `audio/cleanup.py`).
  - **own:** only the part's instrument.
  - **none:** nothing; every note belongs to the part.
- **Drums:** a separate MuScriptor pass on the drum cut or stem, told "drums". The
  result is General MIDI drum keys.
- **Piano engine:** the ByteDance piano model, as an alternative engine for
  piano-only clips. It does detect velocity and pedal, but they are dropped.
- **Discarded parts:**
  - fewer than 12 notes: noise;
  - auto-detected parts that repeat a bigger part: ≥ 60% of the notes match its
    pitch within 0.1 s.

### 5. Clean-up steps (user-run, undoable versions; `steps.py`, `audio/cleanup.py`)
No AI is involved; these use the audio spectrum and note rules.
- **Merge re-strikes:** a held note chopped into pieces, with no new attack in the
  audio.
- **Remove doubled:** the same note at the same moment in two parts (cut leakage).
- **Remove quiet:** faint leaks far below a cut's real notes.
- **Remove strays:** notes octaves away from everything else in the part.

### 6. Notation (`notation/score.py`, `notation/export.py`, `notation/drums.py`)
- **Rhythm:** notes are quantized to a 16th-note grid. There are no triplets, no
  swing and no tuplets.
- **Simplifying:**
  - notes under 60 ms are dropped;
  - melodic instruments keep only their top note (bass instruments their bottom
    note);
  - chords are thinned to 3 notes.
- **Key:** one key for the whole clip, from music21's key analysis.
- **Staff layout:**
  - clef chosen from the range; piano, organ and harp on a grand staff; basses written
    an octave up;
  - drums on a percussion staff, with x heads for cymbals.
- **Playback and MIDI** follow the quantized sheet with a flat velocity (80), which is
  why playback can sound stiff even when the notes are right.

## What has been measured

- **Ear-verified ≈1:1:** the isolated violin of *Reanimate* (100.9–112.3 s) and of
  *VACANT INTERFERENCE* (≈12.6–42.6 s).
- **Telling MuScriptor every instrument** found real leaks in VACANT INTERFERENCE:
  "bassoon" went from 167 to 50 notes, and "synth lead" from 44 to 13.
- **Note starts:** told every instrument, MuScriptor lands 79–82% of violin note
  starts within 50 ms of an audio attack, against 36–68% before.
- **Mislabels:** in one 6-minute cut, 80 s of real violin were labelled guitar. The
  loudness check recovered 108 of those 197 notes.
- ***Queen's Game*** (raw mix, no trusted reference):
  - the analysis's 5 specific labels scored 0.30;
  - three broad labels (piano, strings, voice) scored 0.53.
- **Piano model vs MuScriptor:** on the Queen's Game piano stem, the ByteDance model
  matched far more of the reference piano than MuScriptor did. It also over-wrote:
  208 notes against the reference's 83.
- **No benchmark harness yet:** there is no script that scores notes against a
  reference (pitch plus onset within 50 ms) on a fixed set of clips. It's planned in
  `tuning-ideas.md`. Every claim above comes from one-off checks.

## Known gaps

1. **No repeatable scoring:** no fixed test set, no metrics log, no MAESTRO or other
   ground-truth clips in a harness.
2. **Rhythm:**
   - one global tempo, no rubato or tempo changes;
   - x/4 only;
   - 16th grid only, so triplets and swing are written wrong.
3. **Detection precision:**
   - over-detection in dense mixes;
   - family confusion (piano vs electric piano, violin vs strings);
   - labels too specific for MuScriptor to use well (see Queen's Game).
4. **Voice** comes out weak: no dedicated singing transcriber.
5. **Dynamics:** no velocity, articulation or pedal. Playback is stiff.
6. **Engraving:**
   - one key for the song, so enharmonic spelling suffers when the music modulates;
   - no chord symbols;
   - no voice separation inside a staff (two melodic lines on one staff).
7. **Isolation:**
   - SAM can't tell two similar synths or guitars apart;
   - leakage remains;
   - chained isolation exists only in the lab.

## Questions to ask

### Measuring
- What's the smallest benchmark that would tell us honestly how far we are from a
  commercial transcriber? Which datasets have true notes for pop/rock/orchestral
  mixes, not only solo piano (MAESTRO, Slakh2100, URMP, GuitarSet, MusicNet…), and
  which metrics (mir_eval note F1 with or without offsets, multi-instrument F1,
  per-instrument F1)?
- How should a sheet be scored for readability (rhythm and spelling errors), not only
  note accuracy?
- What do commercial services publish or claim about accuracy, and how can it be
  checked fairly on the same clips?

### Timing and rhythm
- How to support tempo changes and rubato: a tempo map from beat-this beats instead of
  one BPM?
- How to detect compound meters (6/8, 12/8) and swing, and quantize to triplets
  without breaking straight passages (adaptive grids, or a model per bar)?
- Would beat tracking on the drum or bass cut beat the full mix in dense songs?

### Instrument detection
- How to reduce over-detection: calibrate PE-A-Frame per label, use a stricter
  threshold in dense or electronic mixes, use temporal smoothing, or confirm by
  isolating and re-scoring?
- Are there better open models than PE-A-Frame for multi-label instrument recognition
  in mixes (e.g. trained on OpenMIC or MTG-Jamendo)?
- Should suggestions favour broad groups (strings, keys, voice) over specific labels,
  since MuScriptor handled broad labels better?

### Separation
- When does chained isolation (drums out, then piano from the remainder) beat a single
  cut? How should it be measured?
- Combine Demucs and SAM: run SAM on the matching Demucs stem instead of the full mix?
- How to tell two instruments of one family apart (guitar 1 vs guitar 2): stereo
  position, register, or describing them in the prompt?

### Transcription
- Per-instrument specialists beside MuScriptor: is it worth the complexity?
  - piano: ByteDance or Transkun, with pedal and velocity;
  - voice: ROSVOT or VOCANO;
  - guitar: a tablature-aware model;
  - bass: a dedicated model.
- How to combine several transcriptions of one part (raw mix, stem, SAM cut) into one
  better result: voting or confidence-weighted merging?
- Can velocity be estimated for MuScriptor notes from the cut's loudness at each
  onset?
- Is fine-tuning MuScriptor on Slakh-style data with our own label set worth it, or
  are prompting and post-processing enough?

### Notation
- Local key and chord detection, to spell accidentals better and add chord symbols?
- Voice separation within a staff (melody vs accompaniment), and better hand
  splitting for piano?
- How do commercial outputs handle quantization versus readability (simplified vs
  faithful versions)?

### Product parity
- Which features do people expect from a "good" transcription service that we lack
  (instrument parts, tabs, lyrics, tempo-following playback, PDF and MusicXML
  quality), and which of them fit our scope (`vision.md`)?
- Where does a local, multi-model pipeline have a real advantage (privacy, any text
  description to isolate, undoable clean-up) worth leaning into?

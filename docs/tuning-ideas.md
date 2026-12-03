# Tuning ideas

The models are good enough. The violin parts of *Reanimate* and *VACANT INTERFERENCE*
came out almost 1:1. What's left is tuning everything around the models: how a part is
cut out, which instruments the transcriber is told about, which notes are kept, and how
the result is played back. Every idea below is a guess until it's measured.

## How to test

Measure each change before keeping it; don't judge by ear alone (Pianolyze's MIDI
sounded convincing at first and wasn't).

- **Test cases.** Short clips, each with reference notes:
  - **True notes:** a few MAESTRO piano clips (the dataset ships the exact notes played).
    These keep the numbers honest.
  - **Ear-verified:** the violin of *Reanimate* (100.9–112.3 s) and *VACANT INTERFERENCE*
    (about 12.6–42.6 s). A change must not make these worse.
  - **Known weak:** *Queen's Game*. There's no trusted reference, so track note counts
    and listen.
- **One script** runs a setup on every case and scores notes per part (right pitch,
  start within 50 ms). It appends one line per run to a results log: date, code
  version, setup, scores.
- **Copyright:** the song clips stay in a git-ignored folder. Only the script and the
  results log are committed.

## Ideas

### 1. Leaks from other instruments in an isolated part

**Seen:** the best violin came from isolation, even when the full mix was recommended.
But sometimes the guitar leaks into the violin cut: a short burst, and a wrong note
written as violin.

**Why it happens:** each cut is transcribed with only its own label
(`_transcribe_part`, `server/transcriber/audio/pipeline.py`). MuScriptor is told
"this is a violin", so anything it hears in the cut becomes violin, including the
leaked guitar.

Ideas, cheapest first:

- **a. Tell the transcriber every chosen instrument, keep only the cut's own.**
  Transcribe the violin cut with labels [violin, guitar, …]. Keep the notes labelled
  violin and drop the ones it labels guitar. The model sorts out the leak itself.
  No extra model or VRAM, and it's about as fast as now.
  **Built (2026-12-03), together with b.** First results, on saved cuts:
  - **Leaks found:** on the VACANT INTERFERENCE clip, most of the "bassoon" (167 → 50
    notes) and "synth lead" (44 → 13) were bass and guitar leaking into those cuts.
  - **Note starts moved:** told every instrument, MuScriptor puts the violin's note
    starts 20–60 ms later. They land closer to the attacks librosa finds in the audio:
    79–82% within 50 ms, against 36–68% before. So the old ear-verified violins differ
    from the new ones on timing alone.
  - **Mislabels:** on the full 6-minute VACANT INTERFERENCE cut, MuScriptor labelled
    80 s of real violin as guitar. Idea b's check got 108 of those 197 notes back.
  - **Still to do:** judge by ear. Library jobs tagged `[leak check]` against the
    originals (`268f05ccec41`, `cb0156c6f06d`).
- **b. Compare each note across the cuts.** For each violin note, measure how loud that
  pitch is at that moment in the violin cut and in the other cuts. `Spectrum.loudness`
  in `cleanup.py` already does this measurement. If it's clearly louder in the guitar
  cut, drop it from the violin. No AI involved.
- **c. Instrument range.** A violin can't play below G3 (MIDI 55). Notes outside an
  instrument's real range are leaks. It's trivial, but it only catches low leaks.
- **d. Re-run isolation.** Run SAM Audio again on the violin cut. This could remove more
  of the guitar, but it may also dull the violin, and it doubles the isolation time.
  Test it after a–c.
- **e. One note at a time for solo instruments.** A solo violin rarely plays two notes at
  once (double stops exist but are rare). For a solo part, keep only the strongest note
  at each moment.

### 2. Piano: the dedicated piano model next to MuScriptor

The test on Queen's Game: on Demucs's piano stem, the ByteDance piano model matched far
more of the reference piano than MuScriptor did on the same stem. It also measures how
hard each note was played, and the pedal.

- When piano is among the chosen instruments, use the piano stem through the piano model
  for the piano part. MuScriptor keeps everything else.
- **Risk:** it turns everything it hears into piano (synth leaking into the stem). It
  wrote 208 notes where the reference had 83. Fix with a minimum loudness (the
  reference's quietest note was 60) and/or idea 1b.
- Later, try **Transkun** (state of the art, detects pedal, public weights) against the
  ByteDance model.

### 3. Fewer, broader instrument names

On Queen's Game (raw mix), the analysis's 5 suggestions (synth pad, contrabass, voice,
piano, timpani) scored 0.30. Three broad ones (piano, strings, voice) scored 0.53. With
too many specific labels, MuScriptor puts notes on the wrong part (it ignored "synth pad"
and wrote everything as piano).

- Try one catch-all label (e.g. strings) for everything that isn't piano, voice or a
  clear solo instrument. The sheet can still put the low notes on a bass staff.
- Have the analysis suggest fewer instruments, merging families of similar ones.
- **To listen to:** Queen's Game raw jobs `[raw: piano + strings + voice]` (366 strings,
  181 piano, 72 voice notes) and `[raw: strings only]` (448 notes), against
  `6034aba46d5f` (the analysis's suggestions).

### 4. Vocals

MuScriptor's voice part is weak. Try: isolate the vocals, then use a dedicated singing
transcriber (ROSVOT or VOCANO) that writes one clean melody line.

### 5. Performance playback

Playback and MIDI export currently use the sheet (`_play_events`,
`server/transcriber/notation/export.py`). Notes are snapped to the grid, overlapping
voices are merged, and every note has the same loudness (80). That's why it can sound
stiff even when the notes are right.

- Keep each note's real timing, loudness and pedal for playback and MIDI export. The
  sheet stays snapped to the grid for reading.
- Muting parts and the clean-up steps must apply to both.

### 6. Chords

- Chord symbols above the staff (Cm, G7), built from the notes we already have. No new
  model. They could also improve how notes are written (F♯ or G♭) by using the chord
  instead of one key for the whole song.
- Don't use chords to remove notes: that cuts real passing notes.

### 7. Beat tracking on the stems

The beat tracker runs on the full mix (`service.py`). In isolation mode, try it on the
drum or bass stem for a steadier grid in dense mixes.

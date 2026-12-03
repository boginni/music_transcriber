# Vision

This is what the project is for and where it's heading, written at the point
where it stopped being simple. It doesn't say how to build anything; see
[tuning-ideas.md](tuning-ideas.md) and
[sam-description-lab.md](sam-description-lab.md) for working plans. It is
meant to guide the cleanup and the next design decisions.

## The goal

Turn a real recording (a song as you hear it, every instrument mixed
together) into sheet music you can **trust**: notes that sound like the
recording when played back, part by part.

"Trust" is measured, not felt. A transcription is good when it holds up
against the recording, by ear and by numbers. The bar is set by parts that
already came out almost 1:1: the violin of *Reanimate* and of *VACANT
INTERFERENCE*.

Everything runs locally on the user's own GPU. There's no account, no
upload, and nothing leaves the machine.

## What it should let you do

- **Pick any part of any recording** and work on it: a few seconds, a
  section, the whole song.
- **Get each instrument out of the mix** as cleanly as possible, by whatever
  works:
  - a text description to SAM, in any wording;
  - removing what's in the way first, such as drums;
  - a chain of steps, each building on the last.
- **Say what's musically there**, separately from how it was found. "The
  rhythm guitar of this song" is one idea. It may come from many extractions,
  wordings and clips, and one extraction may hold several instruments.
- **Transcribe** each instrument into notes, written the way that instrument
  is written: clef, chords or a melody line, sounding octave.
- **Check everything against the recording:**
  - listen to any version beside the original, time-aligned;
  - mute, solo, slow down;
  - follow along on the sheet as it plays.
- **Clean up** the notes with steps that are explained, adjustable and
  undoable, so every change can be compared and reverted.
- **Compare** ways of doing the same thing side by side: two wordings, two
  models, two transcriptions of one part. Rate them, and keep what wins.
- **Build up a song** from its best parts: the best extraction and
  transcription per instrument, per section, assembled into one score.
- **Export** to standard formats (MusicXML, MIDI) for real notation software.

## The ideas it's built on

These are the concepts the project has grown into. They used to be one thing
and are now separate.

- **Recording:** the song, as the user has it.
- **Clip:** a span of a recording. Many clips per recording, possibly
  overlapping.
- **Extraction:** audio derived from a clip by an operation (a SAM
  description, drum removal, …), possibly from another extraction. These
  form a tree, and every node stays time-aligned with the original clip.
- **Instrument (or role):** what is musically there. It relates
  many-to-many with extractions.
- **Transcription:** the notes of one instrument, with a history of
  versions.
- **Sheet / score:** a selection of transcriptions, written and played
  together, possibly across clips.
- **Experiment:** a deliberate comparison with ratings and notes, so that
  choices rest on evidence.

These are three different questions that must not be collapsed again:
1. what the isolator is told to look for;
2. what instrument is really there;
3. how it gets written and played.

## How it should be approached

- **Measure before keeping.** Every idea is a guess until it's tested on the
  reference cases. The golden parts must never get worse. Judging by ear
  alone has misled before (Pianolyze).
- **Experiment first, then promote.** New techniques prove themselves in the
  lab before they become part of the main flow. The model grows around what
  works, not around everything that's possible.
- **One model, not parallel apps.** Projects, transcriptions and the lab
  should share one picture of the domain as they converge.
- **Nothing destructive.** Every derived thing keeps its source. Edits are
  versions, and what was there can always be heard and restored.
- **The user stays in charge.** Detection and recommendations suggest; the
  user decides, and can always override by hand.
- **Explain what the machine did.** Each step says what it does and what it
  changed, in plain words.

## Out of scope

These are things not to attempt; each would turn this into a different
product. They are proposals to confirm or strike.

- **A notation editor.** Engraving fixes and hand-editing every note belong
  in MuseScore, Dorico and the like. Export well instead. Light cleanup
  steps are in scope; a full score editor is not.
- **A DAW or audio editor.** No mixing, effects, recording, or arranging
  audio. Audio processing exists only to extract and check notes.
- **Training models from scratch.** Use, combine and steer existing models
  (SAM Audio, Demucs, PE-A-Frame, MuScriptor, the piano model). Fine-tuning
  may be worth discussing later, but building a model isn't the project.
- **Cloud, accounts, multi-user, sharing.** It stays a local tool on one
  machine. There's no server hosting, no sync, and no collaboration
  features.
- **Real-time or live transcription.** Recordings only, processed in
  seconds to minutes.
- **Other platforms, for now.** It's built and tested only on Linux with an
  NVIDIA GPU. No CPU fallback, no mobile, no web.
- **Drum notation.** Drums are separated and played back, but not written
  as notation.
- **Lyrics and chord symbols** from vocals. Vocals become a melody line;
  words and chord charts are another problem.
- **Distributing music.** Copyrighted recordings and clips stay out of the
  repository and are never published; only code, scripts and result logs
  are shared.
- **Recreating another product.** Others (e.g. Pianolyze) are a point of
  comparison, not a template to copy.

## Open questions

- Is the score per clip, or one per song stitched from clips?
- Can an extraction become a transcription part directly ("use this lab cut
  for the guitar")? This is the first feature that would need the new
  relations.
- When do the files-per-folder storage and cross-references outgrow JSON?
- Which comparisons deserve a permanent place in the app, and which stay in
  the lab?

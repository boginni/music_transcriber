# sheet_music

Sheet music for Flutter: a score model, its engraving, and a view that draws it and
follows whatever is playing.

## Layout

```
lib/src/entities/      the score, its timing, view options, and what a frame of the sheet shows
lib/src/layout/        ScoreLayout: where everything goes at a width (pure geometry)
lib/src/controllers/   ScoreViewStore, ScorePlaybackStore, ScoreViewController
lib/src/components/    stateless widgets and painters that draw what they're given
lib/src/views/         ScoreView: wires a controller, a playhead and the components
```

The same rules as music_transcriber's UI features apply:
- **Stores hold all state, as plain fields:** their "states" would all draw the same thing, so they have no state classes.
  - `ScoreViewStore`: the score, options, layout, and the part transition with its
    collapses.
  - `ScorePlaybackStore`: the playback frame, meaning the cursor and the lit notes.
- **`ScoreViewController` is `const` and makes every decision:**
  - when to lay out again;
  - how hiding or showing a part runs;
  - which notes are lit and how;
  - when and where to scroll;
  - what a tap seeks to.
- **Components decide nothing.** Hand one a layout, a `CollapseEntity` or a
  `PlaybackFrameEntity` and it draws exactly that. Any state can be shown or tested
  without running time.
- **`ScoreView` holds only plumbing:** the animation that moves parts, the sideways
  scroll and a key per line. It passes the playhead, the width and taps to the
  controller.

## Use

```dart
// Built by the caller (a route), like any store and controller.
final controller = ScoreViewController(
  store: ScoreViewStore(),
  playback: ScorePlaybackStore(),
);

controller.load(score, timing, options: const ScoreViewOptionsEntity(staffSpace: 10));
controller.setOptions(options.copyWith(hiddenParts: {'bass'})); // fades the bass out

ScoreView(
  controller: controller,
  playhead: playhead, // a ScorePlayhead: seconds, playing, speed
  colors: ScoreColors.of(Theme.of(context).colorScheme, partIds),
  onSeek: player.seek,
  allHiddenText: l10n.every_part_is_hidden,
);
```

`ScorePlayhead` is a `Listenable` with the time being heard. An audio player is one.
Anything else that moves through the score can be one too.

The lit notes are `NoteMarkEntity`s in the playback frame. `showPlayhead` writes them
for playback. A practice mode can write its own marks into the same store (waiting,
hit, missed) without touching the painters.

The package doesn't parse files. Each app builds a `ScoreEntity` from its own source
(server JSON, MusicXML, MIDI) in its data layer.

Noto Music (SIL OFL 1.1, see `assets/fonts/README.md`) is bundled for clefs, rests and
accidentals.

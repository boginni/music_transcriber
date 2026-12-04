## 0.0.1

- Lifted from music_transcriber's sheet screen.
  - Moved in: `ScoreEntity`, `TimingEntity`, `ScoreLayout`, `ScoreColors` and `noteName`.
- Split into a store, a controller, components and a view:
  - `ScoreViewStore` and `ScorePlaybackStore` hold the state.
  - `ScoreViewController` decides layout, part transitions, lit notes, follow and
    seek.
  - The components and painters only draw.
  - `ScoreView` wires them.
- New entities:
  - `ScoreViewOptionsEntity`
  - `PartsTransitionEntity`
  - `CollapseEntity`
  - `NoteMarkEntity`
  - `PlaybackFrameEntity`
  - `ScrollTargetEntity`
- `ScorePlayhead` replaces the app's player store as what the view follows.
- Noto Music is bundled.
- `TimingEntity.bpmAt` and `speedFor`: the tempo at a speed in whole BPM, and the speed for a BPM (its own rounded tempo is exactly 1).

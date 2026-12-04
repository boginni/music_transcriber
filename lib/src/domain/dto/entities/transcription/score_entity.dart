class ScoreEntity {
  // Key signature: > 0 sharps, < 0 flats.
  final int sharps;
  final int beatsPerBar;
  final int bars;
  final List<ScoreStaffEntity> staves;

  final List<List<int>> groups;

  const ScoreEntity({
    required this.sharps,
    required this.beatsPerBar,
    required this.bars,
    required this.staves,
    required this.groups,
  });

  ScoreEntity withoutParts(Set<String> parts) {
    if (parts.isEmpty) {
      return this;
    }
    final kept = [
      for (final (i, staff) in staves.indexed)
        if (!parts.contains(staff.part)) i,
    ];
    final index = {for (final (n, old) in kept.indexed) old: n};
    return ScoreEntity(
      sharps: sharps,
      beatsPerBar: beatsPerBar,
      bars: bars,
      staves: [for (final i in kept) staves[i]],
      groups: [
        for (final g in groups)
          if (g.where(index.containsKey).toList() case final left
              when left.isNotEmpty)
            [for (final i in left) index[i]!],
      ],
    );
  }
}

enum ClefEntity {
  treble,
  bass,

  // Bass clef sounding an octave lower (bass guitar, contrabass).
  bass8vb,

  // Unpitched: positions follow the treble staff (kick F4, snare C5).
  percussion;

  // Diatonic index of the bottom staff line (E4 treble, G2 bass).
  int get bottomLine => this == treble || this == percussion ? 30 : 18;
}

class ScoreStaffEntity {
  final String part;
  final String name;
  final String abbreviation;
  final ClefEntity clef;

  // An empty bar is a whole-bar rest.
  final List<List<ScoreElementEntity>> measures;

  const ScoreStaffEntity({
    required this.part,
    required this.name,
    required this.abbreviation,
    required this.clef,
    required this.measures,
  });

  // Half-spaces above the bottom line (0 = bottom line, 8 = top line).
  int position(ScoreNoteEntity note) => note.diatonic - clef.bottomLine;
}

class ScoreElementEntity {
  final double start;

  final double offset;
  final double duration;

  final String type;
  final int dots;
  final bool rest;

  final List<ScoreNoteEntity> notes;

  const ScoreElementEntity({
    required this.start,
    required this.offset,
    required this.duration,
    required this.type,
    required this.dots,
    required this.rest,
    required this.notes,
  });

  double get end => start + duration;
}

enum TieEntity { none, start, stop, continued }

class ScoreNoteEntity {
  // 0..6 = C..B.
  final int step;
  final int octave;
  final int alter;

  // Sign to draw: '' | '#' | 'b' | 'n' | '##' | 'bb'.
  final String accidental;
  final TieEntity tie;

  // An x notehead: a cymbal on a percussion staff.
  final bool cross;

  const ScoreNoteEntity({
    required this.step,
    required this.octave,
    required this.alter,
    required this.accidental,
    required this.tie,
    this.cross = false,
  });

  // White-key index (C4 = 28): the vertical position on a staff.
  int get diatonic => octave * 7 + step;

  bool get tiesForward => tie == TieEntity.start || tie == TieEntity.continued;

  bool get tiedFromBefore =>
      tie == TieEntity.stop || tie == TieEntity.continued;
}

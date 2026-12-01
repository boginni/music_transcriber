/// What is written on a sheet, bar by bar (see server/pipeline/notation.py).
/// The app lays it out and draws it itself.
class ScoreEntity {
  /// Key signature: > 0 sharps, < 0 flats.
  final int sharps;
  final int beatsPerBar;
  final int bars;
  final List<ScoreStaffEntity> staves;

  /// Staff indexes drawn together (a piano's two staves share a brace).
  final List<List<int>> groups;

  const ScoreEntity({
    required this.sharps,
    required this.beatsPerBar,
    required this.bars,
    required this.staves,
    required this.groups,
  });

  /// The same score without [parts]' staves (e.g. muted in the mixer).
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

  /// Bass clef sounding an octave lower (bass guitar, contrabass).
  bass8vb;

  /// Diatonic index of the bottom staff line (E4 treble, G2 bass).
  int get bottomLine => this == treble ? 30 : 18;
}

class ScoreStaffEntity {
  /// Id of the part this staff belongs to.
  final String part;
  final String name;
  final String abbreviation;
  final ClefEntity clef;

  /// One list per bar; an empty bar is a whole-bar rest.
  final List<List<ScoreElementEntity>> measures;

  const ScoreStaffEntity({
    required this.part,
    required this.name,
    required this.abbreviation,
    required this.clef,
    required this.measures,
  });

  /// Half-spaces above the bottom line (0 = bottom line, 8 = top line).
  int position(ScoreNoteEntity note) => note.diatonic - clef.bottomLine;
}

/// A note, chord or rest.
class ScoreElementEntity {
  /// Quarter notes from the start of the score.
  final double start;

  /// Quarter notes from the start of its bar.
  final double offset;
  final double duration;

  /// Note value: 'whole', 'half', 'quarter', 'eighth', '16th', '32nd'.
  final String type;
  final int dots;
  final bool rest;

  /// Low to high; empty for rests.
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

/// One notehead.
class ScoreNoteEntity {
  /// 0..6 = C..B.
  final int step;
  final int octave;
  final int alter;

  /// Sign to draw: '' | '#' | 'b' | 'n' | '##' | 'bb'.
  final String accidental;
  final TieEntity tie;

  const ScoreNoteEntity({
    required this.step,
    required this.octave,
    required this.alter,
    required this.accidental,
    required this.tie,
  });

  /// White-key index (C4 = 28): the vertical position on a staff.
  int get diatonic => octave * 7 + step;

  bool get tiesForward => tie == TieEntity.start || tie == TieEntity.continued;

  bool get tiedFromBefore =>
      tie == TieEntity.stop || tie == TieEntity.continued;
}

/// The sheet music the server sends (see server/pipeline/notation.py): what is
/// written, bar by bar. The app lays it out and draws it itself.
library;

/// One notehead of a note or chord.
class ScoreNote {
  const ScoreNote({
    required this.step,
    required this.octave,
    required this.alter,
    this.accidental = '',
    this.tie = '',
  });

  factory ScoreNote.fromJson(List<dynamic> j) => ScoreNote(
    step: j[0] as int,
    octave: j[1] as int,
    alter: j[2] as int,
    accidental: j[3] as String,
    tie: j[4] as String,
  );

  final int step; // 0..6 = C..B
  final int octave;
  final int alter;

  /// Sign to draw: '' | '#' | 'b' | 'n' | '##' | 'bb'.
  final String accidental;

  /// '' | 'start' | 'stop' | 'continue'.
  final String tie;

  /// White-key index (C4 = 28): the vertical position on a staff.
  int get diatonic => octave * 7 + step;

  bool get tiesForward => tie == 'start' || tie == 'continue';
}

/// A note, chord or rest.
class ScoreElement {
  ScoreElement({
    required this.offset,
    required this.duration,
    required this.type,
    required this.dots,
    required this.rest,
    required this.notes,
  });

  factory ScoreElement.fromJson(Map<String, dynamic> j) => ScoreElement(
    offset: (j['o'] as num).toDouble(),
    duration: (j['d'] as num).toDouble(),
    type: j['type'] as String,
    dots: j['dots'] as int,
    rest: j['rest'] as bool,
    notes: [
      for (final n in (j['notes'] as List).cast<List<dynamic>>())
        ScoreNote.fromJson(n),
    ],
  );

  /// Quarter notes from the start of its bar.
  final double offset;
  final double duration;

  /// Note value: 'whole', 'half', 'quarter', 'eighth', '16th', '32nd'.
  final String type;
  final int dots;
  final bool rest;
  final List<ScoreNote> notes; // low to high

  /// Quarter notes from the start of the score (set by [Score]).
  double start = 0;
  double get end => start + duration;
}

class ScoreStaff {
  ScoreStaff({
    required this.part,
    required this.name,
    required this.abbrev,
    required this.clef,
    required this.measures,
  });

  final String part;
  final String name;
  final String abbrev;

  /// 'treble' | 'bass' | 'bass8vb'.
  final String clef;
  final List<List<ScoreElement>> measures;

  /// Diatonic index of the bottom staff line (E4 treble, G2 bass).
  int get bottomLine => clef == 'treble' ? 30 : 18;

  /// Half-spaces above the bottom line (0 = bottom line, 8 = top line).
  int position(ScoreNote n) => n.diatonic - bottomLine;
}

class Score {
  Score._({
    required this.sharps,
    required this.beatsPerBar,
    required this.bars,
    required this.staves,
    required this.groups,
    required this.bpm,
    required this.lead,
  });

  /// [json] is the server's `score`, [timing] its `timing`
  /// (bpm, beatsPerBar, lead: see server/pipeline/engines.py).
  factory Score.fromJson(
    Map<String, dynamic> json,
    Map<String, dynamic> timing,
  ) {
    final beatsPerBar = json['beatsPerBar'] as int;
    final staves = [
      for (final s in (json['staves'] as List).cast<Map<String, dynamic>>())
        ScoreStaff(
          part: s['part'] as String,
          name: s['name'] as String,
          abbrev: s['abbrev'] as String,
          clef: s['clef'] as String,
          measures: [
            for (final (bar, m) in (s['measures'] as List).indexed)
              [
                for (final e in (m as List).cast<Map<String, dynamic>>())
                  ScoreElement.fromJson(e)
                    ..start = bar * beatsPerBar + (e['o'] as num).toDouble(),
              ],
          ],
        ),
    ];
    return Score._(
      sharps: json['sharps'] as int,
      beatsPerBar: beatsPerBar,
      bars: json['bars'] as int,
      staves: staves,
      groups: [
        for (final g in (json['groups'] as List).cast<Map<String, dynamic>>())
          (g['staves'] as List).cast<int>(),
      ],
      bpm: (timing['bpm'] as num).toDouble(),
      lead: (timing['lead'] as num).toDouble(),
    );
  }

  /// Key signature: > 0 sharps, < 0 flats.
  final int sharps;
  final int beatsPerBar;
  final int bars;
  final List<ScoreStaff> staves;

  /// Staff indexes drawn together (a piano's two staves share a brace).
  final List<List<int>> groups;
  final double bpm;

  /// Seconds the score starts before the recording (so bar lines fall on the
  /// downbeats).
  final double lead;

  /// Recording time of a score position in quarter notes, and back.
  double secondsAt(double quarters) => quarters * 60 / bpm - lead;
  double quartersAt(double seconds) => (seconds + lead) * bpm / 60;
}

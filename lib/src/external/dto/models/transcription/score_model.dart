import '../../../../domain/dto/entities/transcription/score_entity.dart';

class ScoreModel extends ScoreEntity {
  const ScoreModel({
    required super.sharps,
    required super.beatsPerBar,
    required super.bars,
    required super.staves,
    required super.groups,
  });

  factory ScoreModel.fromJson(Map<String, dynamic> json) {
    final beatsPerBar = json['beatsPerBar'] as int;
    return ScoreModel(
      sharps: json['sharps'] as int,
      beatsPerBar: beatsPerBar,
      bars: json['bars'] as int,
      staves: [
        for (final s in (json['staves'] as List).cast<Map<String, dynamic>>())
          ScoreStaffModel.fromJson(s, beatsPerBar: beatsPerBar),
      ],
      groups: [
        for (final g in (json['groups'] as List).cast<Map<String, dynamic>>())
          (g['staves'] as List).cast<int>(),
      ],
    );
  }
}

class ScoreStaffModel extends ScoreStaffEntity {
  const ScoreStaffModel({
    required super.part,
    required super.name,
    required super.abbreviation,
    required super.clef,
    required super.measures,
  });

  factory ScoreStaffModel.fromJson(
    Map<String, dynamic> json, {
    required int beatsPerBar,
  }) {
    return ScoreStaffModel(
      part: json['part'] as String,
      name: json['name'] as String,
      abbreviation: json['abbrev'] as String,
      clef: ClefEntity.values.byName(json['clef'] as String),
      measures: [
        for (final (bar, m) in (json['measures'] as List).indexed)
          [
            for (final e in (m as List).cast<Map<String, dynamic>>())
              ScoreElementModel.fromJson(e, barStart: bar * beatsPerBar),
          ],
      ],
    );
  }
}

class ScoreElementModel extends ScoreElementEntity {
  const ScoreElementModel({
    required super.start,
    required super.offset,
    required super.duration,
    required super.type,
    required super.dots,
    required super.rest,
    required super.notes,
  });

  // barStart: quarter notes from the start of the score to its bar.
  factory ScoreElementModel.fromJson(
    Map<String, dynamic> json, {
    required int barStart,
  }) {
    final offset = (json['o'] as num).toDouble();
    return ScoreElementModel(
      start: barStart + offset,
      offset: offset,
      duration: (json['d'] as num).toDouble(),
      type: json['type'] as String,
      dots: json['dots'] as int,
      rest: json['rest'] as bool,
      notes: [
        for (final n in (json['notes'] as List).cast<List<dynamic>>())
          ScoreNoteModel.fromJson(n),
      ],
    );
  }
}

class ScoreNoteModel extends ScoreNoteEntity {
  const ScoreNoteModel({
    required super.step,
    required super.octave,
    required super.alter,
    required super.accidental,
    required super.tie,
    super.cross,
  });

  // `[step, octave, alter, accidental, tie, head]`; head is newer.
  factory ScoreNoteModel.fromJson(List<dynamic> json) {
    return ScoreNoteModel(
      step: json[0] as int,
      octave: json[1] as int,
      alter: json[2] as int,
      accidental: json[3] as String,
      tie: switch (json[4]) {
        'start' => TieEntity.start,
        'stop' => TieEntity.stop,
        'continue' => TieEntity.continued,
        _ => TieEntity.none,
      },
      cross: json.length > 5 && json[5] == 'x',
    );
  }
}

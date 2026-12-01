import 'package:music_transcriber/src/domain/dto/entities/transcription/score_entity.dart';
import 'package:flutter_test/flutter_test.dart';

ScoreStaffEntity _staff(String part) => ScoreStaffEntity(
  part: part,
  name: part,
  abbreviation: part,
  clef: ClefEntity.treble,
  measures: const [],
);

void main() {
  const score = ScoreEntity(
    sharps: 0,
    beatsPerBar: 4,
    bars: 2,
    staves: [],
    groups: [],
  );

  test(
    'given a grand staff and other parts '
    'when some parts are left out '
    'then their staves go and the groups point at the staves left',
    () {
      final full = ScoreEntity(
        sharps: score.sharps,
        beatsPerBar: score.beatsPerBar,
        bars: score.bars,
        staves: [
          _staff('voice'),
          _staff('piano'),
          _staff('piano'),
          _staff('bass'),
        ],
        groups: const [
          [0],
          [1, 2],
          [3],
        ],
      );

      final shown = full.withoutParts({'voice'});

      expect(shown.staves.map((s) => s.part), ['piano', 'piano', 'bass']);
      expect(shown.groups, [
        [0, 1],
        [2],
      ]);
      expect(full.withoutParts({}), same(full));
      expect(full.withoutParts({'voice', 'piano', 'bass'}).staves, isEmpty);
    },
  );
}

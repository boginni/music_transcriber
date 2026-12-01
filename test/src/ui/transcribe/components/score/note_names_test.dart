import 'package:app_template/src/domain/dto/entities/transcription/score_entity.dart';
import 'package:app_template/src/external/dto/models/transcription/sheet_model.dart';
import 'package:app_template/src/ui/transcribe/components/score/score_layout.dart';
import 'package:app_template/src/ui/transcribe/components/score/system_painter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../fixtures/sheet_fixture.dart';

ScoreNoteEntity _note(int step, int alter) => ScoreNoteEntity(
  step: step,
  octave: 4,
  alter: alter,
  accidental: '',
  tie: TieEntity.none,
);

void main() {
  const letters = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
  const solfege = ['Dó', 'Ré', 'Mi', 'Fá', 'Sol', 'Lá', 'Si'];

  test('given notes then they are named in the language, with accidentals', () {
    expect(noteName(letters, _note(0, 1)), 'C♯');
    expect(noteName(solfege, _note(6, -1)), 'Si♭');
    expect(noteName(solfege, _note(4, 0)), 'Sol');
  });

  test(
    'given note names on '
    'then each staff gets room above it and a row where the names go',
    () {
      final score = SheetModel.fromJson(sheetJson(), baseUrl: '').score;

      final plain = ScoreLayout.compute(score, 1000);
      final named = ScoreLayout.compute(score, 1000, noteNames: true);

      final a = plain.systems.first;
      final b = named.systems.first;
      expect(a.nameBottoms, isNull);
      expect(b.nameBottoms, hasLength(score.staves.length));
      expect(b.staffTops.first, greaterThan(a.staffTops.first));
      for (final (i, top) in b.staffTops.indexed) {
        expect(b.nameBottoms![i], lessThanOrEqualTo(top));
      }
    },
  );
}

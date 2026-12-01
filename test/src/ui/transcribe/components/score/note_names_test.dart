import 'package:music_transcriber/src/domain/dto/entities/transcription/score_entity.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
import 'package:music_transcriber/src/ui/transcribe/components/score/score_layout.dart';
import 'package:music_transcriber/src/ui/transcribe/components/score/system_painter.dart';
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
    'then each staff gets a band for them, below the lower staff of a grand staff',
    () {
      final score = SheetModel.fromJson(sheetJson(), baseUrl: '').score;

      final plain = ScoreLayout.compute(score, 1000);
      final named = ScoreLayout.compute(score, 1000, noteNames: true);

      final a = plain.systems.first;
      final b = named.systems.first;
      expect(a.nameBands, isNull);
      final bands = b.nameBands!;
      expect(bands, hasLength(score.staves.length));
      // piano: two staves, names above the upper, below the lower; bass above
      expect([for (final band in bands) band?.below], [false, true, false]);
      expect(bands[0]!.bottom, lessThanOrEqualTo(b.staffTops[0]));
      expect(bands[1]!.top, greaterThanOrEqualTo(b.staffTops[1] + 4 * 8));
      expect(b.height, greaterThan(a.height));
    },
  );

  test('given the one-line view then every bar is on a single line', () {
    final score = SheetModel.fromJson(sheetJson(bars: 12), baseUrl: '').score;

    final pages = ScoreLayout.compute(score, 600);
    final line = ScoreLayout.compute(score, 600, singleLine: true);

    expect(pages.systems.length, greaterThan(1));
    expect(line.systems, hasLength(1));
    expect(line.systems.single.endBar, score.bars);
    expect(line.width, greaterThan(600));
  });
}

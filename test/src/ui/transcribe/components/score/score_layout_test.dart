import 'package:music_transcriber/src/domain/dto/entities/transcription/score_entity.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
import 'package:music_transcriber/src/ui/transcribe/components/score/score_layout.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../fixtures/sheet_fixture.dart';

ScoreEntity _score({int bars = 8}) =>
    SheetModel.fromJson(sheetJson(bars: bars), baseUrl: '').score;

void main() {
  test('breaks lines on whole bars and fills the width', () {
    final layout = ScoreLayout.compute(_score(bars: 40), 800);

    expect(layout.systems.length, greaterThan(1));
    var next = 0;
    for (final s in layout.systems) {
      expect(s.firstBar, next);
      next = s.endBar;
      expect(s.right, lessThanOrEqualTo(800 + 1e-6));
      final qs = s.slots.map((e) => e.$1).toList();
      expect(qs, [...qs]..sort());
    }
    expect(next, 40);
    // Every line but the last is stretched to the full width.
    expect(layout.systems.first.right, closeTo(800, 1));
    // Staves line up: the same onset has the same x in every staff.
    final first = layout.systems.first;
    expect(
      first.elements[0].map((e) => e.x),
      first.elements[1].map((e) => e.x),
    );
    // Systems stack without gaps.
    expect(layout.systems[1].top, layout.systems[0].bottom);
  });

  test('ties point at the next note, also across lines', () {
    final layout = ScoreLayout.compute(_score(bars: 40), 800);
    final first = layout.systems[0];

    final half = first.elements[0][2];
    expect(half.tieToX, first.elements[0][3].x);
    expect(first.elements[0].last.tieToX, first.right);
    expect(layout.systems[1].elements[0].first.tieFromPreviousLine, isTrue);
  });

  test('finds the line and cursor position for a score position', () {
    final layout = ScoreLayout.compute(_score(bars: 40), 800);
    final second = layout.systems[1];
    final (q0, x0) = second.slots[0];
    final (q1, x1) = second.slots[1];

    expect(layout.systemAt(-1), -1);
    expect(layout.systemAt(second.startQ + 0.1), 1);
    expect(second.cursorX(q0), x0);
    expect(second.cursorX((q0 + q1) / 2), closeTo((x0 + x1) / 2, 1e-9));
    expect(second.quartersNear(x1 + 1), q1);
  });

  test('stems point toward the middle line, seconds sit side by side', () {
    final layout = ScoreLayout.compute(_score(), 2000);
    final system = layout.systems.first;

    // C6 above a treble staff: stem down. C3 low in a bass staff: up.
    expect(system.elements[0].first.stemUp, isFalse);
    expect(system.elements[1].first.stemUp, isTrue);
    // C2 below a bass staff: stem up.
    expect(system.elements[2].first.stemUp, isTrue);
    // The E/G chord is a third apart: no displaced heads.
    expect(system.elements[0][2].heads.every((h) => h.dx == 0), isTrue);
  });
}

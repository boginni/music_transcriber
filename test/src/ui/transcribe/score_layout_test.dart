import 'package:app_template/src/ui/transcribe/score_layout.dart';
import 'package:app_template/src/ui/transcribe/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _note(double o, double d, String type, List<List<Object>> notes) =>
    {'o': o, 'd': d, 'type': type, 'dots': 0, 'rest': false, 'notes': notes};

Map<String, dynamic> _rest(double o, double d, String type) =>
    {'o': o, 'd': d, 'type': type, 'dots': 0, 'rest': true, 'notes': <Object>[]};

/// Two bars per staff repeated [bars] / 2 times; the last note of each bar is
/// tied into the next bar.
Score _score({int bars = 8}) {
  List<List<Map<String, dynamic>>> measures(int octave) => [
    for (var b = 0; b < bars; b++)
      [
        _note(0, 1, 'quarter', [[0, octave, 0, '', b == 0 ? '' : 'stop']]),
        _rest(1, 1, 'quarter'),
        _note(2, 2, 'half', [[4, octave, 1, '#', 'start'], [6, octave, 0, '', '']]),
      ],
  ];
  return Score.fromJson(
    {
      'sharps': -2,
      'beatsPerBar': 4,
      'bars': bars,
      'staves': [
        {'part': 'p', 'name': 'Piano RH', 'abbrev': 'Pno. RH', 'clef': 'treble', 'measures': measures(5)},
        {'part': 'p', 'name': 'Piano LH', 'abbrev': 'Pno. LH', 'clef': 'bass', 'measures': measures(3)},
      ],
      'groups': [
        {'part': 'p', 'staves': [0, 1]},
      ],
    },
    {'bpm': 120, 'beatsPerBar': 4, 'lead': 0.5},
  );
}

void main() {
  test('parses positions and timing', () {
    final score = _score();
    final staff = score.staves.first;
    final half = staff.measures[1][2];
    expect(half.start, 6); // bar 2, beat 3
    expect(staff.position(half.notes.first), 9); // E5: a space above the staff
    expect(score.secondsAt(0), -0.5);
    expect(score.quartersAt(score.secondsAt(13)), closeTo(13, 1e-9));
  });

  test('breaks lines on whole bars and fills the width', () {
    final layout = ScoreLayout.compute(_score(bars: 40), 800, sp: 8);
    expect(layout.systems.length, greaterThan(1));
    var next = 0;
    for (final s in layout.systems) {
      expect(s.firstBar, next);
      next = s.endBar;
      expect(s.right, lessThanOrEqualTo(800 + 1e-6));
      expect(s.slots.map((e) => e.$1).toList(), orderedEquals([...s.slots.map((e) => e.$1)]..sort()));
    }
    expect(next, 40);
    // Every line but the last is stretched to the full width.
    expect(layout.systems.first.right, closeTo(800, 1));
    // Staves line up: the same onset has the same x in both.
    final s0 = layout.systems.first;
    expect(s0.elements[0].map((e) => e.x), s0.elements[1].map((e) => e.x));
  });

  test('ties point at the next note, also across lines', () {
    final layout = ScoreLayout.compute(_score(bars: 40), 800, sp: 8);
    final first = layout.systems[0];
    final half = first.elements[0][2];
    expect(half.tieToX, first.elements[0][3].x);
    final lastOfLine = first.elements[0].last;
    expect(lastOfLine.tieToX, first.right);
    expect(layout.systems[1].elements[0].first.tieFromPreviousLine, isTrue);
  });

  test('finds the line and cursor position for a time', () {
    final layout = ScoreLayout.compute(_score(bars: 40), 800, sp: 8);
    expect(layout.systemAt(-1), -1);
    final second = layout.systems[1];
    expect(layout.systemAt(second.startQ + 0.1), 1);
    final (q0, x0) = second.slots[0];
    final (q1, x1) = second.slots[1];
    expect(second.cursorX(q0), x0);
    expect(second.cursorX((q0 + q1) / 2), closeTo((x0 + x1) / 2, 1e-9));
    expect(second.quartersNear(x1 + 1), q1);
  });

  test('stems point toward the middle line', () {
    final layout = ScoreLayout.compute(_score(), 2000, sp: 8);
    final rh = layout.systems.first.elements[0];
    expect(rh.first.stemUp, isFalse); // C6: high above the staff
    final lh = layout.systems.first.elements[1];
    expect(lh.first.stemUp, isTrue); // C4 in bass clef: above the staff
  });
}

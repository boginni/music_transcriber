import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/ui/sheet/components/tempo_widget.dart';

import '../../../../material_app_testing.dart';

void main() {
  Future<List<String>> pumpTempo(
    WidgetTester tester, {
    required int bpm,
  }) async {
    final pressed = <String>[];
    await tester.pumpWidget(
      MaterialAppTesting(
        builder: (context) => Scaffold(
          body: TempoWidget(
            bpm: bpm,
            originalBpm: 120,
            onSlower: () => pressed.add('slower'),
            onFaster: () => pressed.add('faster'),
            onType: () => pressed.add('type'),
            onReset: () => pressed.add('reset'),
          ),
        ),
      ),
    );
    return pressed;
  }

  testWidgets(
    'given the original tempo '
    'then it shows its BPM, with no way back since nothing changed',
    (tester) async {
      await pumpTempo(tester, bpm: 120);

      expect(find.text('♩ = 120'), findsOneWidget);
      expect(find.byKey(const ValueKey('tempo-reset')), findsNothing);
    },
  );

  testWidgets(
    'given a changed tempo '
    'when each button is pressed '
    'then each asks for its own change',
    (tester) async {
      final pressed = await pumpTempo(tester, bpm: 96);

      for (final key in ['slower', 'faster', 'type', 'reset']) {
        await tester.tap(find.byKey(ValueKey('tempo-$key')));
      }

      expect(find.text('♩ = 96'), findsOneWidget);
      expect(pressed, ['slower', 'faster', 'type', 'reset']);
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
import 'package:music_transcriber/src/ui/transcribe/components/score/score_view_component.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/player_store.dart';

import '../../../../fixtures/sheet_fixture.dart';

void main() {
  final sheet = SheetModel.fromJson(sheetJson(bars: 4), baseUrl: 'http://s');
  final piano = sheet.parts.first.id;

  Future<ValueNotifier<Set<String>>> pumpScore(WidgetTester tester) async {
    final hidden = ValueNotifier<Set<String>>({});
    addTearDown(hidden.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ValueListenableBuilder(
              valueListenable: hidden,
              builder: (context, h, _) => ScoreViewComponent(
                score: sheet.score,
                timing: sheet.timing,
                player: PlayerStore(),
                onSeek: (_) {},
                hiddenParts: h,
                partOrder: [for (final p in sheet.parts) p.id],
                allHiddenText: 'All hidden',
              ),
            ),
          ),
        ),
      ),
    );
    return hidden;
  }

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(ScoreViewComponent)).height;

  testWidgets(
    'given a sheet '
    'when a part is hidden, then shown again '
    'then it fades and closes up over a moment (not at once), and opens '
    'back the same way',
    (tester) async {
      final hidden = await pumpScore(tester);
      final full = height(tester);

      hidden.value = {piano};
      await tester.pump();
      // Fading: still taking its room.
      await tester.pump(const Duration(milliseconds: 100));
      expect(height(tester), full);
      // Closing up.
      await tester.pump(const Duration(milliseconds: 250));
      final closing = height(tester);
      expect(closing, lessThan(full));
      await tester.pumpAndSettle();
      final without = height(tester);
      expect(without, lessThan(closing));

      hidden.value = {};
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final opening = height(tester);
      expect(opening, greaterThan(without));
      expect(opening, lessThan(full));
      await tester.pumpAndSettle();
      expect(height(tester), full);
    },
  );

  testWidgets(
    'given a sheet '
    'when every part is hidden '
    'then it says so at once',
    (tester) async {
      final hidden = await pumpScore(tester);
      hidden.value = {for (final p in sheet.parts) p.id};
      await tester.pump();
      expect(find.text('All hidden'), findsOneWidget);
    },
  );
}

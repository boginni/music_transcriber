import 'package:music_transcriber/src/domain/dto/entities/transcription/history_entity.dart';
import 'package:music_transcriber/src/ui/transcribe/components/edit_history_bar_component.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../material_app_testing.dart';

void main() {
  testWidgets(
    'given a branched history '
    'when the history is opened '
    'then versions show newest first with their changes, and one can be restored',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      String? ran;
      int? restored;
      var undone = 0;
      final history = HistoryEntity(
        current: 3,
        versions: [
          VersionEntity(
            id: 1,
            step: VersionEntity.transcription,
            created: DateTime(2026, 12, 1, 10),
            parent: null,
            notes: const {'violin': 183},
            changed: const {},
          ),
          VersionEntity(
            id: 2,
            step: 'merge_restrikes',
            created: DateTime(2026, 12, 1, 11),
            parent: 1,
            notes: const {'violin': 168},
            changed: const {'violin': -15},
          ),
          VersionEntity(
            id: 3,
            step: 'remove_doubled',
            created: DateTime(2026, 12, 1, 12),
            parent: 1,
            notes: const {'violin': 180},
            changed: const {'violin': -3},
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialAppTesting(
          builder: (context) => Scaffold(
            body: EditHistoryBarComponent(
              title: 'Reanimate',
              history: history,
              steps: const [
                StepEntity(id: 'merge_restrikes', name: '', description: ''),
                StepEntity(id: 'remove_doubled', name: '', description: ''),
              ],
              enabled: true,
              onStep: (id) => ran = id,
              onRestore: (id) => restored = id,
              onUndo: () => undone++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Merge re-struck notes'));
      expect(ran, 'merge_restrikes');
      await tester.tap(find.byIcon(Icons.undo));
      expect(undone, 1);

      await tester.tap(find.text('History · v3'));
      await tester.pumpAndSettle();
      final titles = tester
          .widgetList<ListTile>(find.byType(ListTile))
          .map((t) => (t.title! as Text).data);
      expect(titles, [
        'v3 · Remove doubled notes',
        'v2 · Merge re-struck notes',
        'v1 · Transcription',
      ]);
      // v3 came from v1, not v2: a branch
      expect(find.textContaining('from v1'), findsOneWidget);
      expect(find.textContaining('−15 notes (violin −15)'), findsOneWidget);
      expect(find.textContaining('183 notes'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('version-2')),
          matching: find.text('Restore'),
        ),
      );
      await tester.pumpAndSettle();
      expect(restored, 2);
    },
  );
}

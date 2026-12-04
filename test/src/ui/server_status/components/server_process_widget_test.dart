import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/ui/server_status/components/server_process_widget.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_process_store.dart';

import '../../../../material_app_testing.dart';

void main() {
  late List<String> calls;

  setUp(() => calls = []);

  Future<void> pump(
    WidgetTester tester,
    ServerProcessStoreState process, {
    bool online = false,
  }) async {
    await tester.pumpWidget(
      MaterialAppTesting(
        builder: (context) => Scaffold(
          body: ServerProcessWidget(
            process: process,
            online: online,
            onStart: () => calls.add('start'),
            onStop: () => calls.add('stop'),
            onRestart: () => calls.add('restart'),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'given no server running '
    'when "Start server" is tapped '
    'then starting it is asked for',
    (tester) async {
      await pump(tester, ServerProcessStoreState.stopped());
      await tester.tap(find.byKey(const ValueKey('server-start')));
      expect(calls, ['start']);
    },
  );

  testWidgets(
    'given a server started outside the app '
    'when the controls show '
    'then there is nothing to start or stop',
    (tester) async {
      await pump(tester, ServerProcessStoreState.stopped(), online: true);
      expect(find.byKey(const ValueKey('server-outside')), findsOneWidget);
      expect(find.byKey(const ValueKey('server-start')), findsNothing);
      expect(find.byKey(const ValueKey('server-stop')), findsNothing);
    },
  );

  testWidgets(
    'given a server the app started '
    'when restart and stop are tapped '
    'then both are asked for',
    (tester) async {
      await pump(tester, ServerProcessStoreState.running(), online: true);
      await tester.tap(find.byKey(const ValueKey('server-restart')));
      await tester.tap(find.byKey(const ValueKey('server-stop')));
      expect(calls, ['restart', 'stop']);
    },
  );

  testWidgets(
    'given a server that exited on its own '
    'when its exit is tapped '
    'then its last log lines show, and it can be started again',
    (tester) async {
      await pump(
        tester,
        ServerProcessStoreState.exited(1, ['ModuleNotFoundError: torch']),
      );
      expect(find.byKey(const ValueKey('server-start')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('server-log')));
      await tester.pumpAndSettle();
      expect(find.text('ModuleNotFoundError: torch'), findsOneWidget);
    },
  );
}

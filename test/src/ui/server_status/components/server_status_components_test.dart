import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/server_status_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/task_phase_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/task_stage_enum.dart';
import 'package:music_transcriber/src/ui/server_status/components/gpu_status_widget.dart';
import 'package:music_transcriber/src/ui/server_status/components/server_busy_widget.dart';
import 'package:music_transcriber/src/ui/server_status/components/server_task_progress_widget.dart';

import '../../../../material_app_testing.dart';

const _gpu = GpuStatusEntity(
  name: 'RTX 5070 Ti',
  usedMb: 11264,
  totalMb: 16384,
  serverMb: 10240,
  utilization: 97,
  models: ['isolator'],
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialAppTesting(builder: (context) => Scaffold(body: child)),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'given the server reports a task '
    'then its step, progress and time left are shown',
    (tester) async {
      await _pump(
        tester,
        ServerTaskProgressWidget(
          title: 'song',
          cancelling: false,
          onCancel: () {},
          status: const ServerStatusEntity(
            gpu: _gpu,
            task: TaskProgressEntity(
              title: 'song',
              stage: TaskStageEnum.isolate,
              partName: 'Piano',
              step: 3,
              steps: 7,
              fraction: 0.25,
              elapsed: Duration(minutes: 2),
              model: ModelActivityEntity(
                name: 'SAM Audio large (instrument isolator)',
                loading: false,
                gb: 9.84,
                expectedGb: 11.69,
              ),
              phases: [
                TaskPhaseEntity(
                  phase: TaskPhaseEnum.isolate,
                  done: 1,
                  total: 3,
                  fraction: 0.4,
                ),
                TaskPhaseEntity(
                  phase: TaskPhaseEnum.transcribe,
                  done: 0,
                  total: 3,
                  fraction: 0,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Isolating Piano'), findsOneWidget);
      expect(find.text('1 of 3'), findsOneWidget);
      expect(find.text('0 of 3'), findsOneWidget);
      final isolating = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('phase-isolate')),
      );
      expect(isolating.value, 0.4);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('Step 3 of 7'), findsOneWidget);
      expect(find.text('2:00 elapsed · about 6:00 left'), findsOneWidget);
      expect(find.text('11.0 / 16.0 GB'), findsOneWidget);
      expect(find.text('97%'), findsOneWidget);
      expect(
        find.text(
          'SAM Audio large (instrument isolator) working: 9.8G/11.7G of VRAM',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'given a model loading '
    'then that is what the progress says',
    (tester) async {
      await _pump(
        tester,
        ServerTaskProgressWidget(
          title: 'song',
          cancelling: false,
          onCancel: () {},
          status: const ServerStatusEntity(
            task: TaskProgressEntity(
              title: 'song',
              stage: TaskStageEnum.isolate,
              partName: 'Piano',
              loadingModel: 'SAM Audio (instrument isolator)',
              step: 2,
              steps: 5,
              fraction: 0.01,
              elapsed: Duration(seconds: 3),
            ),
          ),
        ),
      );

      expect(
        find.text('Loading SAM Audio (instrument isolator)...'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'given models loaded and nothing running '
    'then they can be unloaded',
    (tester) async {
      var freed = 0;
      await _pump(
        tester,
        GpuStatusWidget(
          status: const ServerStatusEntity(gpu: _gpu),
          onFree: () => freed++,
        ),
      );

      await tester.tap(find.byIcon(Icons.eject));
      expect(freed, 1);
    },
  );

  testWidgets('given no connection then the server shows as offline', (
    tester,
  ) async {
    await _pump(tester, const GpuStatusWidget(status: null));

    expect(find.text('Server offline'), findsOneWidget);
  });

  testWidgets(
    'given a refused task '
    'when the one running ends '
    'then cancel goes away and trying again is possible',
    (tester) async {
      var retried = 0;
      var cancelled = 0;
      Widget busy(ServerStatusEntity status) => ServerBusyWidget(
        task: 'Reanimate',
        status: status,
        cancelling: false,
        onCancel: () => cancelled++,
        onRetry: () => retried++,
        onBack: () {},
      );
      const running = ServerStatusEntity(
        gpu: _gpu,
        task: TaskProgressEntity(
          title: 'Reanimate',
          stage: TaskStageEnum.transcribe,
          step: 2,
          steps: 4,
          fraction: 0.5,
          elapsed: Duration(minutes: 1),
          phases: [],
        ),
      );
      await _pump(tester, busy(running));

      expect(find.textContaining('already running'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cancel-running')));
      await tester.tap(find.byKey(const ValueKey('retry-when-free')));
      expect((cancelled, retried), (1, 0));

      await _pump(tester, busy(const ServerStatusEntity(gpu: _gpu)));
      expect(find.byKey(const ValueKey('cancel-running')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('retry-when-free')));
      expect(retried, 1);
    },
  );
}

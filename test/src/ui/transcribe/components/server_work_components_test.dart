import 'package:app_template/src/domain/dto/entities/transcription/detected_instrument_entity.dart';
import 'package:app_template/src/domain/dto/entities/transcription/instrument_detection_entity.dart';
import 'package:app_template/src/domain/dto/entities/transcription/server_status_entity.dart';
import 'package:app_template/src/ui/transcribe/components/gpu_status_component.dart';
import 'package:app_template/src/ui/transcribe/components/instrument_choice_component.dart';
import 'package:app_template/src/ui/transcribe/components/transcribe_progress_component.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../material_app_testing.dart';

const _gpu = GpuStatusEntity(
  name: 'RTX 5070 Ti',
  usedMb: 11264,
  totalMb: 16384,
  serverMb: 10240,
  utilization: 97,
  models: ['isolator'],
);

const _detection = InstrumentDetectionEntity(
  id: 'fedcba987654',
  title: 'song',
  duration: Duration(minutes: 6),
  instruments: [
    DetectedInstrumentEntity(
      id: 'acoustic_piano',
      name: 'Piano',
      share: 0.9,
      suggested: true,
    ),
    DetectedInstrumentEntity(id: 'drums', name: 'Drums', share: 0.8),
  ],
  estimate: TranscriptionEstimateEntity(
    fixed: Duration(seconds: 60),
    isolate: Duration(seconds: 80),
    transcribe: Duration(seconds: 50),
    transcribeFast: Duration(seconds: 20),
  ),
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
    'given detected instruments '
    'when the choice changes '
    'then the estimate follows and drums alone cannot be transcribed',
    (tester) async {
      Set<String>? sent;
      await _pump(
        tester,
        InstrumentChoiceComponent(
          detection: _detection,
          initial: _detection.suggested,
          fast: false,
          status: null,
          onTranscribe: (chosen) => sent = chosen,
          onBack: () {},
          onCancel: () {},
        ),
      );

      // piano: 60 + 80 + 50
      expect(find.text('Estimated time: 3:10'), findsOneWidget);

      await tester.tap(find.text('Drums'));
      await tester.pump();
      expect(find.text('Estimated time: 4:30'), findsOneWidget);

      await tester.tap(find.text('Piano'));
      await tester.pump();
      expect(
        find.text('Choose at least one instrument besides drums'),
        findsOneWidget,
      );
      await tester.tap(find.text('Transcribe (1)'));
      expect(sent, isNull);

      await tester.tap(find.text('Piano'));
      await tester.pump();
      await tester.tap(find.text('Transcribe (2)'));
      expect(sent, {'acoustic_piano', 'drums'});
    },
  );

  testWidgets(
    'given the server reports a task '
    'then its step, progress and time left are shown',
    (tester) async {
      await _pump(
        tester,
        const TranscribeProgressComponent(
          title: 'song',
          status: ServerStatusEntity(
            gpu: _gpu,
            task: TaskProgressEntity(
              title: 'song',
              stage: TaskStage.isolate,
              partName: 'Piano',
              step: 3,
              steps: 7,
              fraction: 0.25,
              elapsed: Duration(minutes: 2),
              phases: [
                TaskPhaseEntity(
                  phase: TaskPhase.isolate,
                  done: 1,
                  total: 3,
                  fraction: 0.4,
                ),
                TaskPhaseEntity(
                  phase: TaskPhase.transcribe,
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
    },
  );

  testWidgets(
    'given a model loading '
    'then that is what the progress says',
    (tester) async {
      await _pump(
        tester,
        const TranscribeProgressComponent(
          title: 'song',
          status: ServerStatusEntity(
            task: TaskProgressEntity(
              title: 'song',
              stage: TaskStage.isolate,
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
        GpuStatusComponent(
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
    await _pump(tester, const GpuStatusComponent(status: null));

    expect(find.text('Server offline'), findsOneWidget);
  });
}

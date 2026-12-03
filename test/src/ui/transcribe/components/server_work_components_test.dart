import 'package:music_transcriber/src/domain/dto/entities/transcription/project_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine.dart';
import 'package:music_transcriber/src/ui/transcribe/components/transcribe_setup_component.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/transcribe_options_store.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/transcribe_store.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/detected_instrument_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_detection_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/label_mode.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/server_status_entity.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/player_store.dart';
import 'package:music_transcriber/src/ui/transcribe/components/gpu_status_component.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode.dart';
import 'package:music_transcriber/src/ui/transcribe/components/clip_analysis_component.dart';
import 'package:music_transcriber/src/ui/transcribe/components/transcribe_progress_component.dart';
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
    DetectedInstrumentEntity(id: 'violin', name: 'Violin', share: 0.5),
  ],
  estimate: TranscriptionEstimateEntity(
    fixed: Duration(seconds: 60),
    isolate: Duration(seconds: 80),
    transcribe: Duration(seconds: 50),
    transcribeFast: Duration(seconds: 20),
    raw: Duration(seconds: 70),
  ),
  style: MusicStyle.electronic,
  recommended: RecommendationEntity(
    separation: SeparationMode.none,
    instruments: ['acoustic_piano'],
    reason: RecommendationReason.electronic,
  ),
);

final _project = ProjectEntity(
  id: 'fedcba987654',
  title: 'song',
  created: DateTime(2026, 12, 3),
  duration: const Duration(minutes: 6),
  peaks: const [0.1, 0.5, 1],
  url: 'http://s/recording.wav',
);

const _recording = RecordingEntity(
  id: 'fedcba987654',
  title: 'song',
  duration: Duration(minutes: 6),
  peaks: [0.1, 0.5, 1, 0.5, 0.1, 0.3],
  url: 'http://s/recording.wav',
);

const _clip = ClipEntity(
  start: Duration(seconds: 30),
  end: Duration(seconds: 50),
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
    'given instruments to isolate '
    'when the default labelling changes and one is set apart '
    'then each is sent its own, the one set apart standing out',
    (tester) async {
      Map<String, LabelMode>? sentLabels;
      final options = TranscribeOptionsStore();
      final choice = ClipChoice(_project, _clip);
      await _pump(
        tester,
        TranscribeSetupComponent(
          state: TranscribeSetupState(
            choice,
            separation: SeparationMode.instruments,
            back: TranscribeState.project(choice),
            instruments: _detection.instruments,
            detection: _detection,
          ),
          options: options,
          onStart: ({labels = const {}}) => sentLabels = labels,
          onBack: () {},
        ),
      );
      // The models are picked here.
      expect(find.byKey(const ValueKey('isolator')), findsOneWidget);
      expect(find.byKey(const ValueKey('transcriber')), findsOneWidget);
      // Every pitched instrument follows the default.
      expect(find.text('Default (All chosen instruments)'), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('labels-violin')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No labels').last);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.label_important), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('labels-default')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Only itself').last);
      await tester.pumpAndSettle();
      expect(find.text('Default (Only itself)'), findsOneWidget); // piano

      await tester.tap(find.byKey(const ValueKey('start-transcription')));
      expect(sentLabels, {
        'acoustic_piano': LabelMode.own,
        'violin': LabelMode.none,
      });

      // Set to the default, it follows the default again.
      await tester.tap(find.byKey(const ValueKey('labels-default')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No labels').last);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.label_important), findsNothing);
      expect(find.text('Default (No labels)'), findsNWidgets(2));

      // The piano model isn't told instruments: no labelling.
      await tester.tap(find.byKey(const ValueKey('transcriber')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Piano model').last);
      await tester.pumpAndSettle();
      expect(options.engine, TranscriptionEngine.piano);
      expect(find.byKey(const ValueKey('fast')), findsNothing);
      final violin = tester.widget<DropdownButton<LabelMode?>>(
        find.descendant(
          of: find.byKey(const ValueKey('labels-violin')),
          matching: find.byType(DropdownButton<LabelMode?>),
        ),
      );
      expect(violin.onChanged, isNull);
    },
  );

  testWidgets(
    'given an electronic part analyzed '
    'when it opens on isolating and the starred raw recording is picked '
    'then the instruments list gives way to the playable part',
    (tester) async {
      (Set<String>, SeparationMode)? sent;
      var played = false;
      Duration? seeked;
      await _pump(
        tester,
        ClipAnalysisComponent(
          detection: _detection,
          recording: _recording,
          clip: _clip,
          player: PlayerStore(),
          onPlay: () => played = true,
          onPause: () {},
          onSeek: (to) => seeked = to,
          separation: SeparationMode.instruments,
          initial: _detection.recommended!.instruments.toSet(),
          fast: false,
          status: null,
          onTranscribe: (chosen, mode) => sent = (chosen, mode),
          onBack: () {},
          onCancel: () {},
        ),
      );

      expect(find.text('Sounds like electronic music'), findsOneWidget);
      expect(find.textContaining('Synths blur'), findsOneWidget);
      // Isolating first; the recommended mode is starred.
      expect(find.text('Raw recording · Recommended'), findsOneWidget);
      expect(find.text('Drums'), findsOneWidget);
      expect(find.byKey(const ValueKey('clip-preview')), findsNothing);
      expect(find.text('Estimated time: 3:10'), findsOneWidget); // 60+80+50
      await tester.tap(find.text('Drums'));
      await tester.pump();
      expect(find.text('Estimated time: 4:30'), findsOneWidget);

      await tester.tap(find.text('Piano'));
      await tester.pump();
      expect(
        find.text('Choose at least one instrument besides drums'),
        findsOneWidget,
      );
      await tester.tap(find.text('Transcribe'));
      expect(sent, isNull);
      await tester.tap(find.text('Piano'));
      await tester.pump();

      // Raw recording: no list, the part to listen to, one estimate.
      await tester.tap(find.text('Raw recording · Recommended'));
      await tester.pump();
      expect(find.byType(CheckboxListTile), findsNothing);
      final preview = find.byKey(const ValueKey('clip-preview'));
      expect(preview, findsOneWidget);
      expect(find.text('The transcriber is told about: Piano'), findsOneWidget);
      expect(find.text('Estimated time: 1:10'), findsOneWidget);
      await tester.tapAt(tester.getCenter(preview));
      expect(seeked, const Duration(seconds: 40)); // the middle of 0:30-0:50
      expect(played, isFalse);

      await tester.tap(find.text('Transcribe'));
      expect(sent!.$1, {'acoustic_piano'});
      expect(sent!.$2, SeparationMode.none);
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
              model: ModelActivityEntity(
                name: 'SAM Audio large (instrument isolator)',
                loading: false,
                gb: 9.84,
                expectedGb: 11.69,
              ),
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

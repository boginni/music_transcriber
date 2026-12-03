import 'dart:async';
import 'dart:typed_data';

import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/server_status_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/history_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/project_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_detection_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_hint_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/model_size.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/synth_instrument_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_job_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/domain/repositories/audio_repository.dart';
import 'package:music_transcriber/src/domain/repositories/device_runtime_repository.dart';
import 'package:music_transcriber/src/domain/repositories/transcription_repository.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
import 'package:music_transcriber/src/ui/transcribe/components/library_list_component.dart';
import 'package:music_transcriber/src/ui/transcribe/components/project_component.dart';
import 'package:music_transcriber/src/ui/transcribe/components/player_panel_component.dart';
import 'package:music_transcriber/src/ui/transcribe/components/score/score_view_component.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/library_controller.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/library_store.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/player_controller.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/player_store.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/server_status_controller.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/server_status_store.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/sheet_options_store.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/transcribe_controller.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/transcribe_options_store.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/transcribe_store.dart';
import 'package:music_transcriber/src/ui/transcribe/pages/transcribe_page.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../material_app_testing.dart';
import '../../../fixtures/sheet_fixture.dart';

class MockTranscriptionRepository extends Mock
    implements TranscriptionRepository {}

class MockDeviceRuntimeRepository extends Mock
    implements DeviceRuntimeRepository {}

class MockAudioRepository extends Mock implements AudioRepository {}

class FakeSynthesizeParams extends Fake implements SynthesizeParamsEntity {}

class FakeAddClipParams extends Fake implements AddClipParamsEntity {}

class FakeAnalyzeClipParams extends Fake implements AnalyzeClipParamsEntity {}

class FakeTranscribeClipParams extends Fake
    implements TranscribeClipParamsEntity {}

const _detection = InstrumentDetectionEntity(
  id: 'a0000001',
  title: 'Song',
  duration: Duration(seconds: 95),
  instruments: [],
  estimate: TranscriptionEstimateEntity(
    fixed: Duration.zero,
    isolate: Duration.zero,
    transcribe: Duration.zero,
    transcribeFast: Duration.zero,
  ),
);

void main() {
  late MockTranscriptionRepository repository;
  late MockAudioRepository audio;
  late TranscribeController controller;
  late StreamController<ServerStatusEntity> status;

  setUpAll(() {
    registerFallbackValue(FakeSynthesizeParams());
    registerFallbackValue(FakeAddClipParams());
    registerFallbackValue(FakeAnalyzeClipParams());
    registerFallbackValue(FakeTranscribeClipParams());
  });

  setUp(() {
    repository = MockTranscriptionRepository();
    audio = MockAudioRepository();
    when(repository.getInstrumentHints).thenAnswer(
      (_) async => const Result.success([
        InstrumentHintEntity(id: 'voice', name: 'Voice'),
      ]),
    );
    when(repository.getSteps).thenAnswer(
      (_) async => const Result.success([
        StepEntity(
          id: 'remove_doubled',
          name: 'Remove doubled notes',
          description: '',
        ),
      ]),
    );
    when(repository.getProjects).thenAnswer(
      (_) async => Result.success([
        ProjectSummaryEntity(
          id: 'p00000000001',
          title: 'Song',
          created: DateTime(2026, 11, 30, 20),
          duration: const Duration(seconds: 95),
          clips: 1,
          analyses: 0,
          transcriptions: 1,
        ),
      ]),
    );
    when(() => repository.getProject('p00000000001')).thenAnswer(
      (_) async => Result.success(
        ProjectEntity(
          id: 'p00000000001',
          title: 'Song',
          created: DateTime(2026, 11, 30, 20),
          duration: const Duration(seconds: 95),
          peaks: const [0.5, 1, 0.5],
          url: 'http://s/projects/p00000000001/files/recording.wav',
          clips: const [
            ProjectClipEntity(
              id: 'c0000001',
              start: Duration.zero,
              end: Duration(seconds: 95),
            ),
          ],
          analyses: [
            AnalysisSummaryEntity(
              id: 'a0000001',
              name: 'First look',
              clipId: 'c0000001',
              created: DateTime(2026, 12, 1),
            ),
          ],
          transcriptions: [
            TranscriptionJobEntity(
              id: 'abcdef012345',
              name: 'Take 1',
              title: 'Song',
              created: DateTime(2026, 11, 30, 20),
              duration: const Duration(seconds: 95),
              engine: TranscriptionEngine.muscriptor,
              separation: SeparationMode.instruments,
              fast: true,
              hints: const ['Voice'],
              parts: const ['Piano', 'Bass'],
              clipId: 'c0000001',
            ),
          ],
        ),
      ),
    );
    when(() => audio.loadRecording(any())).thenAnswer(
      (_) async => Result.success(Int16List(44100 * 2 * 4)),
    );
    when(() => repository.openJob(any())).thenAnswer(
      (_) async => Result.success(
        SheetModel.fromJson({
          ...sheetJson(),
          'project': 'p00000000001',
          'clip_id': 'c0000001',
        }, baseUrl: 'http://s'),
      ),
    );
    when(() => audio.instruments).thenReturn(const [
      SynthInstrumentEntity(program: 0, name: 'Grand Piano'),
      SynthInstrumentEntity(program: 33, name: 'Electric Bass'),
    ]);
    when(() => audio.synthesize(any())).thenAnswer(
      (_) async => Result.success(Int16List(44100 * 4)),
    );
    status = StreamController<ServerStatusEntity>();
    when(repository.watchStatus).thenAnswer((_) => status.stream);
    controller = TranscribeController(
      repository,
      MockDeviceRuntimeRepository(),
      store: TranscribeStore(),
      optionsStore: TranscribeOptionsStore(),
      sheetOptionsStore: SheetOptionsStore(),
      libraryController: LibraryController(repository, store: LibraryStore()),
      playerController: PlayerController(audio, store: PlayerStore()),
      statusController: ServerStatusController(
        repository,
        store: ServerStatusStore(),
      ),
    );
  });

  testWidgets(
    'given a project with a transcription '
    'when the project is opened and the transcription reopened '
    'then the sheet, mixer and options are shown',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialAppTesting(
          builder: (context) => TranscribePage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      // Welcome: the projects.
      expect(find.byType(ProjectTileComponent), findsOneWidget);
      // How to transcribe is chosen in a project.
      expect(find.text('Instruments: auto-detect'), findsNothing);

      await tester.tap(find.text('Song'));
      await tester.pumpAndSettle();

      // The project: its clip (the whole recording) and its transcription.
      expect(find.byType(ClipCardComponent), findsOneWidget);
      expect(find.text('Whole recording'), findsWidgets);
      await tester.tap(find.text('Take 1'));
      await tester.pumpAndSettle();

      expect(find.byType(ScoreViewComponent), findsOneWidget);
      // Playback at the bottom, with the keyboard shortcuts.
      expect(find.byType(PlayerPanelComponent), findsOneWidget);
      expect(find.byKey(const ValueKey('keyboard-hints')), findsOneWidget);
      // The instruments panel is open: the mixer, each part with its notes.
      expect(find.byType(TrackStripComponent), findsNWidgets(4));
      expect(find.text('Full recording'), findsOneWidget);
      expect(find.text('300 notes'), findsOneWidget);
      // The title is on the page; following the cursor can be turned off.
      expect(find.byKey(const ValueKey('sheet-title')), findsOneWidget);
      final score = find.byType(ScoreViewComponent);
      expect(tester.widget<ScoreViewComponent>(score).follow, isTrue);
      await tester.tap(find.byKey(const ValueKey('follow')));
      await tester.pump();
      expect(tester.widget<ScoreViewComponent>(score).follow, isFalse);

      // Post-processing: what goes on the sheet, then the cleanup steps.
      await tester.tap(find.text('Post-processing'));
      await tester.pumpAndSettle();
      expect(find.byType(TrackStripComponent), findsNothing);
      expect(find.text('Piano · 300'), findsOneWidget);
      // Nothing changed yet: "Update sheet" is disabled.
      final update = find.widgetWithText(FilledButton, 'Update sheet');
      expect(tester.widget<FilledButton>(update).onPressed, isNull);
      await tester.tap(find.text('Vocals · 40'));
      await tester.pump();
      expect(tester.widget<FilledButton>(update).onPressed, isNotNull);
      expect(find.text('Remove doubled notes'), findsOneWidget);
      expect(find.text('History · v1'), findsOneWidget);
      await tester.tap(find.text('Info'));
      await tester.pumpAndSettle();
      expect(find.text('Guitar: skipped (nearly silent)'), findsOneWidget);
      // Tapping the open one closes it.
      await tester.tap(find.text('Info'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('panel-info')), findsNothing);

      // Wider pages for wide displays.
      await tester.tap(find.byIcon(Icons.fit_screen_outlined));
      await tester.pumpAndSettle();
      expect(controller.sheetOptionsStore.width, SheetWidth.full);

      // Back goes to the sheet's project.
      await tester.tap(find.byKey(const ValueKey('to-project')));
      await tester.pumpAndSettle();
      expect(controller.store.state, isA<TranscribeProjectState>());
    },
  );

  testWidgets(
    'given an open sheet '
    'when a part is muted in the mixer, then hidden with its eye '
    'then muted it stays on the sheet, hidden it leaves it; and the arrow '
    'keys move the playhead',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialAppTesting(
          builder: (context) => TranscribePage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Song'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take 1'));
      await tester.pumpAndSettle();

      ScoreViewComponent view() =>
          tester.widget<ScoreViewComponent>(find.byType(ScoreViewComponent));
      expect(view().hiddenParts, isEmpty);

      final piano = controller.playerController.store.tracks.first;
      await controller.playerController.setSource(piano, TrackSource.off);
      await tester.pumpAndSettle();
      expect(view().hiddenParts, isEmpty);
      // Unless muted parts are chosen to leave the sheet.
      await tester.tap(find.byKey(const ValueKey('hide-muted')));
      await tester.pumpAndSettle();
      expect(view().hiddenParts, {'piano'});
      await tester.tap(find.byKey(const ValueKey('hide-muted')));
      await tester.pumpAndSettle();
      expect(view().hiddenParts, isEmpty);
      await tester.tap(find.byKey(const ValueKey('eye-piano')));
      await tester.pumpAndSettle();
      expect(view().hiddenParts, {'piano'});
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      // The ones that are off can be left out of the panel.
      expect(find.byKey(const ValueKey('strip-piano')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hide-disabled')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('strip-piano')), findsNothing);
      expect(find.textContaining(' hidden'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hide-disabled')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Note names'));
      await tester.pumpAndSettle();
      expect(view().noteNames, ['C', 'D', 'E', 'F', 'G', 'A', 'B']);

      // Zoom (buttons and Ctrl +) and the one-line view.
      await tester.tap(find.byIcon(Icons.zoom_in));
      await tester.pumpAndSettle();
      expect(view().staffSpace, 12.5);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();
      expect(view().staffSpace, 15);
      await tester.tap(find.byIcon(Icons.view_week_outlined));
      await tester.pumpAndSettle();
      expect(view().horizontal, isTrue);

      final store = controller.playerController.store;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      // 5 s on, but the synthesized parts are only 2 s long.
      expect(store.position, store.length);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(store.position, Duration.zero);
    },
  );

  testWidgets(
    'given a part analyzed before '
    'when analyzing it '
    'then a setup page offers its earlier analysis, or a new one with the '
    'detector chosen there',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      when(() => repository.addClip(any())).thenAnswer(
        (_) async => const Result.success(
          ProjectClipEntity(
            id: 'c0000001',
            start: Duration.zero,
            end: Duration(seconds: 95),
          ),
        ),
      );
      when(
        () => repository.getAnalysis('p00000000001', 'a0000001'),
      ).thenAnswer((_) async => const Result.success(_detection));
      when(
        () => repository.analyzeClip(any()),
      ).thenAnswer((_) async => const Result.success(_detection));
      await tester.pumpWidget(
        MaterialAppTesting(
          builder: (context) => TranscribePage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Song'));
      await tester.pumpAndSettle();
      // The project page has no model options of its own.
      expect(find.byKey(const ValueKey('detector')), findsNothing);
      expect(find.byKey(const ValueKey('fast')), findsNothing);

      await tester.tap(find.text('Detect instruments'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('detector')), findsOneWidget);
      verifyNever(() => repository.analyzeClip(any()));
      await tester.tap(find.byKey(const ValueKey('use-a0000001')));
      await tester.pumpAndSettle();
      verify(
        () => repository.getAnalysis('p00000000001', 'a0000001'),
      ).called(1);
      verifyNever(() => repository.analyzeClip(any()));

      // From the analysis, the arrow goes back to the project (not the
      // projects).
      await tester.tap(find.byKey(const ValueKey('to-project')));
      await tester.pumpAndSettle();
      expect(controller.store.state, isA<TranscribeProjectState>());
      await tester.tap(find.text('Detect instruments'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detector')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PE-A-Frame small').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('start-analysis')));
      await tester.pumpAndSettle();
      final params =
          verify(() => repository.analyzeClip(captureAny())).captured.single
              as AnalyzeClipParamsEntity;
      expect(params.detector, ModelSize.small);
    },
  );

  testWidgets(
    'given a part '
    'when transcribed raw '
    'then a setup page picks the transcriber before it starts',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      when(() => repository.addClip(any())).thenAnswer(
        (_) async => const Result.success(
          ProjectClipEntity(
            id: 'c0000001',
            start: Duration.zero,
            end: Duration(seconds: 95),
          ),
        ),
      );
      when(() => repository.transcribeClip(any())).thenAnswer(
        (_) async => Result.success(
          SheetModel.fromJson(sheetJson(), baseUrl: 'http://s'),
        ),
      );
      await tester.pumpWidget(
        MaterialAppTesting(
          builder: (context) => TranscribePage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Song'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Transcribe raw'));
      await tester.pumpAndSettle();
      verifyNever(() => repository.transcribeClip(any()));
      expect(find.byKey(const ValueKey('isolator')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('transcriber')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('MuScriptor small').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('fast')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('start-transcription')));
      await tester.pumpAndSettle();

      final params =
          verify(() => repository.transcribeClip(captureAny())).captured.single
              as TranscribeClipParamsEntity;
      expect(params.options.separation, SeparationMode.none);
      expect(params.options.muscriptor, MuscriptorSize.small);
      expect(params.options.fast, isTrue);
      expect(params.analysisId, isNull);
    },
  );

  testWidgets(
    'given a project '
    'when its instruments are chosen by hand '
    'then nothing is detected, and the ticked ones are isolated and named '
    'with no analysis',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      when(() => repository.addClip(any())).thenAnswer(
        (_) async => const Result.success(
          ProjectClipEntity(
            id: 'c0000001',
            start: Duration.zero,
            end: Duration(seconds: 95),
          ),
        ),
      );
      when(() => repository.transcribeClip(any())).thenAnswer(
        (_) async => Result.success(
          SheetModel.fromJson(sheetJson(), baseUrl: 'http://s'),
        ),
      );
      await tester.pumpWidget(
        MaterialAppTesting(
          builder: (context) => TranscribePage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Song'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('choose-instruments')));
      await tester.pumpAndSettle();
      verifyNever(() => repository.analyzeClip(any()));
      expect(find.byKey(const ValueKey('instrument-filter')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('instrument-filter')),
        'zzz',
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('instrument-voice')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('instrument-filter')),
        'voi',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('instrument-voice')));
      await tester.pump();
      expect(find.text('1 chosen'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Transcribe'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('start-transcription')));
      await tester.pumpAndSettle();

      final params =
          verify(() => repository.transcribeClip(captureAny())).captured.single
              as TranscribeClipParamsEntity;
      expect(params.options.separation, SeparationMode.instruments);
      expect(params.options.hints, ['voice']);
      expect(params.analysisId, isNull);
    },
  );
}

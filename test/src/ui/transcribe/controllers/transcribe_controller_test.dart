import 'dart:async';
import 'dart:typed_data';

import 'package:music_transcriber/src/domain/dto/entities/picked_file_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/detected_instrument_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_detection_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_hint_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/label_mode.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/model_size.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/project_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/server_status_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/sheet_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_job_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/domain/repositories/audio_repository.dart';
import 'package:music_transcriber/src/domain/repositories/device_runtime_repository.dart';
import 'package:music_transcriber/src/domain/repositories/transcription_repository.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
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
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';

import '../../../fixtures/sheet_fixture.dart';

class MockTranscriptionRepository extends Mock
    implements TranscriptionRepository {}

class MockDeviceRuntimeRepository extends Mock
    implements DeviceRuntimeRepository {}

class MockAudioRepository extends Mock implements AudioRepository {}

class FakeSynthesizeParams extends Fake implements SynthesizeParamsEntity {}

class FakeRescoreParams extends Fake implements RescoreParamsEntity {}

class FakeCreateProjectParams extends Fake
    implements CreateProjectParamsEntity {}

class FakeAddClipParams extends Fake implements AddClipParamsEntity {}

class FakeSetInstrumentParams extends Fake
    implements SetInstrumentParamsEntity {}

class FakeAnalyzeClipParams extends Fake implements AnalyzeClipParamsEntity {}

class FakeTranscribeClipParams extends Fake
    implements TranscribeClipParamsEntity {}

final _project = ProjectEntity(
  id: 'fedcba987654',
  title: 'song',
  created: DateTime(2026, 12, 3),
  duration: const Duration(minutes: 6),
  peaks: const [0.5, 1, 0.25],
  url: 'http://s/projects/fedcba987654/files/recording.wav',
  clips: const [_projectClip],
  analyses: [
    AnalysisSummaryEntity(
      id: 'a1234567',
      name: '',
      clipId: _projectClip.id,
      created: DateTime(2026, 12, 3),
    ),
  ],
  transcriptions: [
    TranscriptionJobEntity(
      id: 'abcdef012345',
      title: 'song',
      created: DateTime(2026, 12, 3),
      duration: const Duration(minutes: 1),
      engine: TranscriptionEngine.muscriptor,
      separation: SeparationMode.none,
      fast: false,
      hints: const [],
      parts: const ['Piano'],
      clipId: _projectClip.id,
    ),
  ],
);

const _clip = ClipEntity(
  start: Duration(seconds: 80),
  end: Duration(seconds: 140),
);

/// [_clip], as the server keeps it.
const _projectClip = ProjectClipEntity(
  id: 'c1234567',
  start: Duration(seconds: 80),
  end: Duration(seconds: 140),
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
    DetectedInstrumentEntity(
      id: 'drums',
      name: 'Drums',
      share: 0.8,
      suggested: true,
    ),
    DetectedInstrumentEntity(id: 'cello', name: 'Cello', share: 0.2),
  ],
  estimate: TranscriptionEstimateEntity(
    fixed: Duration(seconds: 60),
    isolate: Duration(seconds: 80),
    transcribe: Duration(seconds: 50),
    transcribeFast: Duration(seconds: 20),
  ),
);

SheetEntity _sheet({String id = 'abcdef012345'}) =>
    SheetModel.fromJson(sheetJson(id: id), baseUrl: 'http://s');

void main() {
  late MockTranscriptionRepository repository;
  late MockDeviceRuntimeRepository runtime;
  late MockAudioRepository audio;
  late TranscribeController controller;
  late StreamController<ServerStatusEntity> status;

  setUpAll(() {
    registerFallbackValue(FakeSynthesizeParams());
    registerFallbackValue(FakeRescoreParams());
    registerFallbackValue(FakeCreateProjectParams());
    registerFallbackValue(FakeAddClipParams());
    registerFallbackValue(FakeSetInstrumentParams());
    registerFallbackValue(FakeAnalyzeClipParams());
    registerFallbackValue(FakeTranscribeClipParams());
  });

  setUp(() {
    repository = MockTranscriptionRepository();
    runtime = MockDeviceRuntimeRepository();
    audio = MockAudioRepository();
    when(() => audio.synthesize(any())).thenAnswer(
      (_) async => Result.success(Int16List(8)),
    );
    when(() => audio.loadRecording(any())).thenAnswer(
      (_) async => Result.success(Int16List(8)),
    );
    when(repository.getProjects).thenAnswer(
      (_) async => const Result.success(<ProjectSummaryEntity>[]),
    );
    when(() => repository.getProject(any())).thenAnswer(
      (_) async => Result.success(_project),
    );
    when(() => repository.addClip(any())).thenAnswer(
      (_) async => const Result.success(_projectClip),
    );
    status = StreamController<ServerStatusEntity>();
    when(repository.watchStatus).thenAnswer((_) => status.stream);
    controller = TranscribeController(
      repository,
      runtime,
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

  group('open', () {
    test(
      'given a saved job '
      'when it is opened '
      'then the sheet is shown, its options reset and its parts loaded',
      () async {
        final sheet = _sheet();
        when(() => repository.openJob(sheet.id)).thenAnswer(
          (_) async => Result.success(sheet),
        );

        await controller.open(sheet.id);

        expect(controller.store.state, isA<TranscribeReadyState>());
        expect(controller.store.sheet, sheet);
        expect(controller.sheetOptionsStore.selection, {'piano', 'bass'});
        expect(controller.sheetOptionsStore.changed, isFalse);
        final tracks = controller.playerController.store.tracks;
        expect(tracks.map((t) => t.id), ['piano', 'bass', 'mix', 'drums']);
        await untilCalled(() => audio.synthesize(any()));
      },
    );

    test(
      'given the server fails '
      'when a job is opened '
      'then the failure is shown and reported',
      () async {
        when(() => repository.openJob('x')).thenAnswer(
          (_) async => const Result.failure(TestFailure()),
        );

        await expectLater(controller.open('x'), throwsA(isA<TestFailure>()));

        expect(controller.store.state, isA<TranscribeFailureState>());
      },
    );
  });

  test(
    'given parts toggled on the sheet '
    'when re-scoring '
    'then the selection goes in score order with simplify',
    () async {
      final sheet = _sheet();
      when(() => repository.openJob(sheet.id)).thenAnswer(
        (_) async => Result.success(sheet),
      );
      when(() => repository.rescore(any())).thenAnswer(
        (_) async => Result.success(sheet),
      );
      await controller.open(sheet.id);

      controller.sheetOptionsStore
        ..setPart('piano', selected: false)
        ..setPart('vocals', selected: true)
        ..setPart('piano', selected: true)
        ..simplify = false;
      expect(controller.sheetOptionsStore.changed, isTrue);
      await controller.rescore();

      final params =
          verify(() => repository.rescore(captureAny())).captured.single
              as RescoreParamsEntity;
      expect(params.jobId, sheet.id);
      expect(params.partIds, ['piano', 'bass', 'vocals']);
      expect(params.simplify, isFalse);
    },
  );

  group('a project', () {
    const file = PickedFileEntity(path: '/a/song.mp3', name: 'song.mp3');

    setUp(() {
      when(
        () => runtime.pickFile(
          label: any(named: 'label'),
          extensions: any(named: 'extensions'),
        ),
      ).thenAnswer((_) async => const Result.success(file));
      when(() => repository.createProject(any())).thenAnswer(
        (_) async => Result.success(_project),
      );
      when(() => repository.analyzeClip(any())).thenAnswer(
        (_) async => const Result.success(_detection),
      );
      when(() => repository.transcribeClip(any())).thenAnswer(
        (_) async => Result.success(_sheet(id: _project.id)),
      );
    });

    test(
      'given a picked file '
      'when it becomes a project '
      'then the project opens, the whole recording selected and ready to listen to',
      () async {
        final states = <TranscribeState>[];
        controller.store.addListener(() => states.add(controller.store.state));

        await controller.createProject('Audio');

        expect(states.map((s) => s.runtimeType), [
          TranscribeOpeningState,
          TranscribeProjectState,
        ]);
        final open = controller.store.state as TranscribeProjectState;
        expect(open.choice.clip, _project.recording.whole);
        verify(() => audio.loadRecording(_project.url)).called(1);
        verifyNever(() => repository.transcribeClip(any()));
      },
    );

    test(
      'given a part analyzed '
      'when transcribed as stems '
      'then its clip is sent with the options and the analysis it followed',
      () async {
        controller.optionsStore
          ..separation = SeparationMode.stems
          ..fast = true;
        await controller.createProject('Audio');

        await controller.analyzeClip(_clip);
        await controller.transcribeChosen(const {}, SeparationMode.stems);

        final params =
            verify(
                  () => repository.transcribeClip(captureAny()),
                ).captured.single
                as TranscribeClipParamsEntity;
        expect(params.projectId, _project.id);
        expect(params.clipId, _projectClip.id);
        expect(params.analysisId, _detection.id);
        expect(params.options.separation, SeparationMode.stems);
        expect(params.options.fast, isTrue);
        expect(controller.store.state, isA<TranscribeReadyState>());
        final clip =
            verify(() => repository.addClip(captureAny())).captured.single
                as AddClipParamsEntity;
        expect(clip.clip, _clip);
      },
    );

    test(
      'given a shown sheet '
      'when going back to its project '
      'then the project opens with the clip of the sheet selected',
      () async {
        final sheet = SheetModel.fromJson({
          ...sheetJson(),
          'project': _project.id,
          'clip_id': _projectClip.id,
          'clip': [80, 140],
        }, baseUrl: 'http://s');
        when(() => repository.openJob(sheet.id)).thenAnswer(
          (_) async => Result.success(sheet),
        );
        await controller.open(sheet.id);

        await controller.backToProject();

        verify(() => repository.getProject(_project.id)).called(1);
        final open = controller.store.state as TranscribeProjectState;
        expect(open.choice.clip, _clip);
      },
    );

    test(
      'given an open project '
      'when a saved analysis is opened '
      'then it is offered to transcribe from, its clip chosen',
      () async {
        when(() => repository.getAnalysis(_project.id, 'a1234567')).thenAnswer(
          (_) async => const Result.success(_detection),
        );
        await controller.openProject(_project.id);

        await controller.openAnalysis(_project.analyses.single);

        final choosing = controller.store.state as TranscribeChoosingState;
        expect(choosing.clip, _projectClip);
        expect(choosing.initial, {'acoustic_piano', 'drums'});
        verifyNever(() => repository.analyzeClip(any()));
      },
    );

    test(
      'given an open project '
      'when its clip, analysis and transcription are renamed or deleted '
      'then the server is told and the project reloads, the selection kept',
      () async {
        when(
          () => repository.renameClip(any(), any(), any()),
        ).thenAnswer((_) async => const Result.success());
        when(
          () => repository.deleteAnalysis(any(), any()),
        ).thenAnswer((_) async => const Result.success());
        when(
          () => repository.renameJob(any(), any()),
        ).thenAnswer(
          (_) async => Result.success(_project.transcriptions.single),
        );
        when(
          () => repository.deleteJob(any()),
        ).thenAnswer((_) async => const Result.success());
        await controller.openProject(_project.id);
        controller.selectClip(_clip);

        await controller.renameClip(_projectClip, 'chorus');
        await controller.deleteAnalysis(_project.analyses.single);
        await controller.renameTranscription(
          _project.transcriptions.single,
          'violin only',
        );
        await controller.deleteTranscription(_project.transcriptions.single);

        verify(
          () => repository.renameClip(_project.id, _projectClip.id, 'chorus'),
        ).called(1);
        verify(
          () => repository.deleteAnalysis(_project.id, 'a1234567'),
        ).called(1);
        verify(
          () => repository.renameJob('abcdef012345', 'violin only'),
        ).called(1);
        verify(() => repository.deleteJob('abcdef012345')).called(1);
        verify(() => repository.getProject(_project.id)).called(5);
        final open = controller.store.state as TranscribeProjectState;
        expect(open.choice.clip, _clip);
      },
    );

    test(
      'given an open project '
      'when it is deleted '
      'then the projects are shown again without it',
      () async {
        when(
          () => repository.deleteProject(_project.id),
        ).thenAnswer((_) async => const Result.success());
        await controller.openProject(_project.id);

        await controller.deleteProject();

        verify(() => repository.deleteProject(_project.id)).called(1);
        expect(controller.store.state, isA<TranscribeIdleState>());
        expect(
          controller.libraryController.store.state,
          isA<LibraryEmptyState>(),
        );
      },
    );
  });

  test(
    'given a part '
    'when its instrument changes '
    'then it is re-synthesized and the choice saved on the server',
    () async {
      final sheet = _sheet();
      when(() => repository.openJob(sheet.id)).thenAnswer(
        (_) async => Result.success(sheet),
      );
      when(() => repository.setInstrument(any())).thenAnswer(
        (_) async => const Result.success(),
      );
      await controller.open(sheet.id);
      await pumpEventQueue();
      final piano = controller.playerController.store.tracks.first;
      clearInteractions(audio);

      await controller.setInstrument(piano, 40);

      expect(piano.program, 40);
      final synth =
          verify(() => audio.synthesize(captureAny())).captured.single
              as SynthesizeParamsEntity;
      expect(synth.program, 40);
      final saved =
          verify(() => repository.setInstrument(captureAny())).captured.single
              as SetInstrumentParamsEntity;
      expect((saved.partId, saved.program), ('piano', 40));
    },
  );

  group('each instrument isolated', () {
    const file = PickedFileEntity(path: '/a/song.mp3', name: 'song.mp3');

    setUp(() async {
      when(
        () => runtime.pickFile(
          label: any(named: 'label'),
          extensions: any(named: 'extensions'),
        ),
      ).thenAnswer((_) async => const Result.success(file));
      when(() => repository.createProject(any())).thenAnswer(
        (_) async => Result.success(_project),
      );
      when(() => repository.analyzeClip(any())).thenAnswer(
        (_) async => const Result.success(_detection),
      );
      when(() => repository.transcribeClip(any())).thenAnswer(
        (_) async => Result.success(_sheet(id: _detection.id)),
      );
      controller.optionsStore.separation = SeparationMode.instruments;
    });

    test(
      'given a part chosen '
      'when analyzed '
      'then its instruments are found first and offered, suggested ones ticked',
      () async {
        await controller.createProject('Audio');
        final states = <TranscribeState>[];
        controller.store.addListener(() => states.add(controller.store.state));

        await controller.analyzeClip(_clip);

        expect(states.map((s) => s.runtimeType), [
          TranscribeDetectingState,
          TranscribeChoosingState,
        ]);
        final params =
            verify(() => repository.analyzeClip(captureAny())).captured.single
                as AnalyzeClipParamsEntity;
        expect(params.clipId, _projectClip.id);
        final choosing = controller.store.state as TranscribeChoosingState;
        expect(choosing.initial, {'acoustic_piano', 'drums'});
        expect(controller.store.isBusy, isFalse);
        verifyNever(() => repository.transcribeClip(any()));
      },
    );

    test(
      'given a part being analyzed '
      'when cancelled '
      'then the server is told to stop and the part is shown again',
      () async {
        final analysis = Completer<Result<InstrumentDetectionEntity>>();
        when(
          () => repository.analyzeClip(any()),
        ).thenAnswer((_) => analysis.future);
        when(
          repository.cancelTask,
        ).thenAnswer((_) async => const Result.success());
        await controller.createProject('Audio');

        final analyzing = controller.analyzeClip(_clip);
        expect(controller.store.state, isA<TranscribeDetectingState>());
        await controller.cancelWork();
        expect(controller.store.cancelling, isTrue);
        verify(repository.cancelTask).called(1);

        analysis.complete(const Result.failure(TestFailure()));
        await analyzing;
        final state = controller.store.state as TranscribeProjectState;
        expect(state.choice.clip, _clip);
        expect(controller.store.cancelling, isFalse);
      },
    );

    test(
      'given a transcription '
      'when cancelled '
      'then the choice it was started from is shown again, nothing opened',
      () async {
        final transcription = Completer<Result<SheetEntity>>();
        when(
          () => repository.transcribeClip(any()),
        ).thenAnswer((_) => transcription.future);
        when(
          repository.cancelTask,
        ).thenAnswer((_) async => const Result.success());
        await controller.createProject('Audio');
        await controller.analyzeClip(_clip);

        final transcribing = controller.transcribeChosen({
          'acoustic_piano',
        }, SeparationMode.instruments);
        expect(controller.store.state, isA<TranscribeTranscribingState>());
        await controller.cancelWork();
        transcription.complete(const Result.failure(TestFailure()));
        await transcribing;

        expect(controller.store.state, isA<TranscribeChoosingState>());
        expect(controller.store.sheet, isNull);
      },
    );

    test(
      'given a transcription that finished before the cancel reached it '
      'then its sheet is shown anyway',
      () async {
        final transcription = Completer<Result<SheetEntity>>();
        when(
          () => repository.transcribeClip(any()),
        ).thenAnswer((_) => transcription.future);
        when(
          repository.cancelTask,
        ).thenAnswer((_) async => const Result.success());
        await controller.createProject('Audio');

        final transcribing = controller.transcribeRaw(_clip);
        await controller.cancelWork();
        transcription.complete(Result.success(_sheet(id: _detection.id)));
        await transcribing;

        expect(controller.store.state, isA<TranscribeReadyState>());
        expect(controller.store.cancelling, isFalse);
      },
    );

    test(
      'given a part chosen '
      'when transcribed raw '
      'then there is no analysis and the engine hears the mix with the named instruments',
      () async {
        controller.optionsStore
          ..availableHints = const [
            InstrumentHintEntity(id: 'synth_lead', name: 'Synth lead'),
          ]
          ..setHint('synth_lead', selected: true);
        await controller.createProject('Audio');

        await controller.transcribeRaw(_clip);

        verifyNever(() => repository.analyzeClip(any()));
        final params =
            verify(
                  () => repository.transcribeClip(captureAny()),
                ).captured.single
                as TranscribeClipParamsEntity;
        expect(params.clipId, _projectClip.id);
        expect(params.analysisId, isNull);
        expect(params.options.engine, TranscriptionEngine.muscriptor);
        expect(params.options.separation, SeparationMode.none);
        expect(params.options.hints, ['synth_lead']);
        expect(controller.optionsStore.separation, SeparationMode.none);
        expect(controller.store.state, isA<TranscribeReadyState>());
      },
    );

    test(
      'given the instruments offered '
      'when some are chosen '
      'then exactly those are transcribed in that part, in detection order',
      () async {
        controller.optionsStore.fast = true;
        await controller.createProject('Audio');
        await controller.analyzeClip(_clip);

        await controller.transcribeChosen({
          'drums',
          'acoustic_piano',
        }, SeparationMode.instruments);

        final params =
            verify(
                  () => repository.transcribeClip(captureAny()),
                ).captured.single
                as TranscribeClipParamsEntity;
        expect(params.projectId, _project.id);
        expect(params.clipId, _projectClip.id);
        expect(params.options.separation, SeparationMode.instruments);
        expect(params.options.hints, ['acoustic_piano', 'drums']);
        expect(params.options.fast, isTrue);
        expect(controller.store.state, isA<TranscribeReadyState>());
      },
    );

    test(
      'given instruments chosen '
      'when going on to transcribe '
      'then the setup page comes first, back keeps the choice, and starting '
      'sends the models and labels picked there',
      () async {
        await controller.createProject('Audio');
        await controller.analyzeClip(_clip);

        controller.prepareChosen({
          'drums',
          'acoustic_piano',
        }, SeparationMode.instruments);
        var setup = controller.store.state as TranscribeSetupState;
        expect(setup.instruments.map((i) => i.id), ['acoustic_piano', 'drums']);
        verifyNever(() => repository.transcribeClip(any()));

        controller.backToClip();
        final choosing = controller.store.state as TranscribeChoosingState;
        expect(choosing.initial, {'drums', 'acoustic_piano'});

        controller.prepareChosen({
          'acoustic_piano',
        }, SeparationMode.instruments);
        setup = controller.store.state as TranscribeSetupState;
        controller.optionsStore
          ..isolator = ModelSize.small
          ..muscriptor = MuscriptorSize.medium;
        await controller.startSetup(
          labels: const {'acoustic_piano': LabelMode.own},
        );

        final params =
            verify(
                  () => repository.transcribeClip(captureAny()),
                ).captured.single
                as TranscribeClipParamsEntity;
        expect(params.clipId, _projectClip.id);
        expect(params.analysisId, _detection.id);
        expect(params.options.hints, ['acoustic_piano']);
        expect(params.options.labels, {'acoustic_piano': LabelMode.own});
        expect(params.options.isolator, ModelSize.small);
        expect(params.options.muscriptor, MuscriptorSize.medium);
        expect(controller.store.state, isA<TranscribeReadyState>());
      },
    );

    test(
      'given instruments named as hints '
      'when the detection misses one '
      'then it is offered anyway and the named ones are ticked',
      () async {
        controller.optionsStore
          ..availableHints = const [
            InstrumentHintEntity(id: 'acoustic_piano', name: 'Piano'),
            InstrumentHintEntity(id: 'voice', name: 'Voice'),
          ]
          ..setHint('voice', selected: true);
        await controller.createProject('Audio');

        await controller.analyzeClip(_clip);

        final choosing = controller.store.state as TranscribeChoosingState;
        expect(choosing.detection.instruments.map((i) => i.id), [
          'acoustic_piano',
          'drums',
          'cello',
          'voice',
        ]);
        expect(choosing.initial, {'voice', 'drums'});
      },
    );

    test(
      'given the instruments offered '
      'when going back '
      'then the same part is being chosen again',
      () async {
        await controller.createProject('Audio');
        await controller.analyzeClip(_clip);

        controller.backToClip();

        final open = controller.store.state as TranscribeProjectState;
        expect(open.choice.clip, _clip);
      },
    );
    test(
      'given a recommendation '
      'when the part is analyzed '
      'then its mode and instruments are preselected',
      () async {
        when(() => repository.analyzeClip(any())).thenAnswer(
          (_) async => const Result.success(
            InstrumentDetectionEntity(
              id: 'fedcba987654',
              title: 'song',
              duration: Duration(minutes: 1),
              instruments: [],
              estimate: TranscriptionEstimateEntity(
                fixed: Duration.zero,
                isolate: Duration.zero,
                transcribe: Duration.zero,
                transcribeFast: Duration.zero,
              ),
              style: MusicStyle.electronic,
              recommended: RecommendationEntity(
                separation: SeparationMode.none,
                instruments: ['synth_lead', 'electric_bass'],
                reason: RecommendationReason.electronic,
              ),
            ),
          ),
        );
        await controller.createProject('Audio');

        await controller.analyzeClip(_clip);

        final choosing = controller.store.state as TranscribeChoosingState;
        // Opens on isolating; the recommendation is starred in the choice.
        expect(choosing.separation, SeparationMode.instruments);
        expect(choosing.initial, {'synth_lead', 'electric_bass'});

        await controller.transcribeChosen(const {
          'synth_lead',
        }, SeparationMode.none);
        expect(controller.optionsStore.separation, SeparationMode.none);
        final params =
            verify(
                  () => repository.transcribeClip(captureAny()),
                ).captured.single
                as TranscribeClipParamsEntity;
        expect(params.options.hints, ['synth_lead']);
      },
    );
  });

  group('editing history', () {
    test(
      'given an open sheet '
      'when a step runs, then undo '
      'then each shows the new sheet from the same spot, undo restoring the parent',
      () async {
        final sheet = _sheet();
        when(() => repository.openJob(sheet.id)).thenAnswer(
          (_) async => Result.success(sheet),
        );
        final edited = SheetModel.fromJson({
          ...sheetJson(),
          'history': {
            'current': 2,
            'versions': [
              {
                'id': 1,
                'step': 'transcription',
                'created': 0,
                'parent': null,
                'notes': {},
                'changed': {},
              },
              {
                'id': 2,
                'step': 'remove_doubled',
                'created': 1,
                'parent': 1,
                'notes': {},
                'changed': {'bass': -8},
              },
            ],
          },
        }, baseUrl: 'http://s');
        when(() => repository.runStep(sheet.id, 'remove_doubled')).thenAnswer(
          (_) async => Result.success(edited),
        );
        when(() => repository.restoreVersion(sheet.id, 1)).thenAnswer(
          (_) async => Result.success(sheet),
        );
        await controller.open(sheet.id);

        await controller.runStep('remove_doubled');
        expect(controller.store.sheet?.history?.current, 2);

        await controller.undo();
        verify(() => repository.restoreVersion(sheet.id, 1)).called(1);
        expect(controller.store.sheet?.history?.current, 1);

        // nothing to undo from the transcription itself
        await controller.undo();
        verifyNever(() => repository.restoreVersion(sheet.id, 0));
      },
    );
  });
}

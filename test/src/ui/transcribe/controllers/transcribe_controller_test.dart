import 'dart:async';
import 'dart:typed_data';

import 'package:app_template/src/domain/dto/entities/picked_file_entity.dart';
import 'package:app_template/src/domain/dto/entities/transcription/detected_instrument_entity.dart';
import 'package:app_template/src/domain/dto/entities/transcription/instrument_detection_entity.dart';
import 'package:app_template/src/domain/dto/entities/transcription/instrument_hint_entity.dart';
import 'package:app_template/src/domain/dto/entities/transcription/separation_mode.dart';
import 'package:app_template/src/domain/dto/entities/transcription/server_status_entity.dart';
import 'package:app_template/src/domain/dto/entities/transcription/sheet_entity.dart';
import 'package:app_template/src/domain/dto/entities/transcription/transcription_job_entity.dart';
import 'package:app_template/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:app_template/src/domain/repositories/audio_repository.dart';
import 'package:app_template/src/domain/repositories/device_runtime_repository.dart';
import 'package:app_template/src/domain/repositories/transcription_repository.dart';
import 'package:app_template/src/external/dto/models/transcription/sheet_model.dart';
import 'package:app_template/src/ui/transcribe/controllers/library_controller.dart';
import 'package:app_template/src/ui/transcribe/controllers/library_store.dart';
import 'package:app_template/src/ui/transcribe/controllers/player_controller.dart';
import 'package:app_template/src/ui/transcribe/controllers/player_store.dart';
import 'package:app_template/src/ui/transcribe/controllers/server_status_controller.dart';
import 'package:app_template/src/ui/transcribe/controllers/server_status_store.dart';
import 'package:app_template/src/ui/transcribe/controllers/sheet_options_store.dart';
import 'package:app_template/src/ui/transcribe/controllers/transcribe_controller.dart';
import 'package:app_template/src/ui/transcribe/controllers/transcribe_options_store.dart';
import 'package:app_template/src/ui/transcribe/controllers/transcribe_store.dart';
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

class FakeTranscribeFileParams extends Fake
    implements TranscribeFileParamsEntity {}

class FakeSetInstrumentParams extends Fake
    implements SetInstrumentParamsEntity {}

class FakeDetectFileParams extends Fake implements DetectFileParamsEntity {}

class FakeTranscribeDetectionParams extends Fake
    implements TranscribeDetectionParamsEntity {}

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
    registerFallbackValue(FakeTranscribeFileParams());
    registerFallbackValue(FakeSetInstrumentParams());
    registerFallbackValue(FakeDetectFileParams());
    registerFallbackValue(FakeTranscribeDetectionParams());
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
    when(repository.getJobs).thenAnswer(
      (_) async => const Result.success(<TranscriptionJobEntity>[]),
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

  test(
    'given a picked file '
    'when transcribing '
    'then options are sent and the library reloads',
    () async {
      const file = PickedFileEntity(path: '/a/song.mp3', name: 'song.mp3');
      when(
        () => runtime.pickFile(
          label: any(named: 'label'),
          extensions: any(named: 'extensions'),
        ),
      ).thenAnswer((_) async => const Result.success(file));
      when(() => repository.transcribeFile(any())).thenAnswer(
        (_) async => Result.success(_sheet()),
      );
      controller.optionsStore
        ..separation = SeparationMode.stems
        ..fast = true;

      final states = <TranscribeState>[];
      controller.store.addListener(
        () => states.add(controller.store.state),
      );

      await controller.pickAndTranscribe('Audio');

      expect(states.map((s) => s.runtimeType), [
        TranscribeTranscribingState,
        TranscribeReadyState,
      ]);
      final params =
          verify(() => repository.transcribeFile(captureAny())).captured.single
              as TranscribeFileParamsEntity;
      expect(params.file, file);
      expect(params.options.separation, SeparationMode.stems);
      expect(params.options.fast, isTrue);
      expect(params.options.hints, isEmpty);
      expect(controller.canTranscribeAgain, isTrue);
      verify(repository.getJobs).called(1);
    },
  );

  test(
    'given the shown job '
    'when it is deleted '
    'then the page goes back to idle and the library reloads',
    () async {
      final sheet = _sheet();
      when(() => repository.openJob(sheet.id)).thenAnswer(
        (_) async => Result.success(sheet),
      );
      when(() => repository.deleteJob(sheet.id)).thenAnswer(
        (_) async => const Result.success(),
      );
      await controller.open(sheet.id);

      await controller.delete(sheet.id);

      expect(controller.store.state, isA<TranscribeIdleState>());
      expect(
        controller.libraryController.store.state,
        isA<LibraryEmptyState>(),
      );
    },
  );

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

    setUp(() {
      when(
        () => runtime.pickFile(
          label: any(named: 'label'),
          extensions: any(named: 'extensions'),
        ),
      ).thenAnswer((_) async => const Result.success(file));
      when(() => repository.detectFile(any())).thenAnswer(
        (_) async => const Result.success(_detection),
      );
      when(() => repository.transcribeDetection(any())).thenAnswer(
        (_) async => Result.success(_sheet(id: _detection.id)),
      );
      controller.optionsStore.separation = SeparationMode.instruments;
    });

    test(
      'given a picked file '
      'when transcribing '
      'then its instruments are found first and offered, suggested ones ticked',
      () async {
        final states = <TranscribeState>[];
        controller.store.addListener(() => states.add(controller.store.state));

        await controller.pickAndTranscribe('Audio');

        expect(states.map((s) => s.runtimeType), [
          TranscribeDetectingState,
          TranscribeChoosingState,
        ]);
        final choosing = controller.store.state as TranscribeChoosingState;
        expect(choosing.initial, {'acoustic_piano', 'drums'});
        expect(controller.store.isBusy, isFalse);
        verifyNever(() => repository.transcribeFile(any()));
        verifyNever(() => repository.transcribeDetection(any()));
      },
    );

    test(
      'given the instruments offered '
      'when some are chosen '
      'then exactly those are transcribed, in the detection order',
      () async {
        controller.optionsStore.fast = true;
        await controller.pickAndTranscribe('Audio');

        await controller.transcribeChosen({'drums', 'acoustic_piano'});

        final params =
            verify(
                  () => repository.transcribeDetection(captureAny()),
                ).captured.single
                as TranscribeDetectionParamsEntity;
        expect(params.detectionId, _detection.id);
        expect(params.instruments, ['acoustic_piano', 'drums']);
        expect(params.options.fast, isTrue);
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

        await controller.pickAndTranscribe('Audio');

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
      'given a shown sheet '
      'when the choice is cancelled '
      'then the sheet comes back',
      () async {
        final sheet = _sheet();
        when(() => repository.openJob(sheet.id)).thenAnswer(
          (_) async => Result.success(sheet),
        );
        when(() => repository.detectAgain(sheet.id)).thenAnswer(
          (_) async => const Result.success(_detection),
        );
        await controller.open(sheet.id);

        await controller.transcribeAgain();
        expect(controller.store.state, isA<TranscribeChoosingState>());
        controller.cancelChoice();

        expect(controller.store.sheet, sheet);
      },
    );
  });
}

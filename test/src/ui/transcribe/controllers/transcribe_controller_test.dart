import 'dart:typed_data';

import 'package:app_template/src/domain/dto/entities/picked_file_entity.dart';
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

SheetEntity _sheet({String id = 'abcdef012345'}) =>
    SheetModel.fromJson(sheetJson(id: id), baseUrl: 'http://s');

void main() {
  late MockTranscriptionRepository repository;
  late MockDeviceRuntimeRepository runtime;
  late MockAudioRepository audio;
  late TranscribeController controller;

  setUpAll(() {
    registerFallbackValue(FakeSynthesizeParams());
    registerFallbackValue(FakeRescoreParams());
    registerFallbackValue(FakeTranscribeFileParams());
    registerFallbackValue(FakeSetInstrumentParams());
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
    controller = TranscribeController(
      repository,
      runtime,
      store: TranscribeStore(),
      optionsStore: TranscribeOptionsStore(),
      sheetOptionsStore: SheetOptionsStore(),
      libraryController: LibraryController(repository, store: LibraryStore()),
      playerController: PlayerController(audio, store: PlayerStore()),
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
        ..separate = true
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
      expect(params.options.separate, isTrue);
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
}

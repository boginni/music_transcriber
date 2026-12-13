import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_hint_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/label_mode_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/model_size_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/muscriptor_size_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/part_request_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/sheet_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine_enum.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/domain/failures/route_failures.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_controller.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_store.dart';
import 'package:music_transcriber/src/ui/transcription_setup/controllers/transcription_setup_controller.dart';
import 'package:music_transcriber/src/ui/transcription_setup/controllers/transcription_setup_store.dart';

import '../../../fixtures/mocks.dart';
import '../../../fixtures/transcription_fixture.dart';

void main() {
  late MockTranscriptionRepository repository;
  late MockServerRepository server;

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockTranscriptionRepository();
    server = quietServer();
    when(
      () => repository.getProject(any()),
    ).thenAnswer((_) async => Result.success(project));
    when(
      () => repository.getAnalysis(project.id, 'a1234567'),
    ).thenAnswer((_) async => const Result.success(detection));
    when(
      () => repository.addClip(any()),
    ).thenAnswer((_) async => const Result.success(projectClip));
    when(
      () => repository.transcribeClip(any()),
    ).thenAnswer((_) async => Result.success(sheet()));
  });

  TranscriptionSetupController controllerFor({
    SeparationModeEnum? separation = SeparationModeEnum.instruments,
    List<String> instruments = const ['acoustic_piano', 'drums'],
    String? analysisId = 'a1234567',
    List<PartRequestEntity> ownParts = const [],
  }) => TranscriptionSetupController(
    repository,
    server,
    store: TranscriptionSetupStore(),
    statusController: ServerStatusController(
      server,
      store: ServerStatusStore(),
    ),
    projectId: project.id,
    range: clip,
    separation: separation,
    instrumentIds: instruments,
    ownParts: ownParts,
    analysisId: analysisId,
  );

  TranscribeClipParamsEntity sent() =>
      verify(() => repository.transcribeClip(captureAny())).captured.single
          as TranscribeClipParamsEntity;

  test(
    'given instruments chosen after an analysis '
    'when started with the models and labels picked '
    'then they are sent with the analysis followed and the job id handed back',
    () async {
      final controller = controllerFor();
      await controller.init();
      final setup = controller.store.state as TranscriptionSetupStoreSetupState;
      expect(setup.instruments.map((i) => i.name), ['Piano', 'Drums']);

      controller
        ..setIsolator(ModelSizeEnum.small)
        ..setTranscriber(
          TranscriptionEngineEnum.muscriptor,
          MuscriptorSizeEnum.medium,
        )
        ..setFast(true)
        ..setDefaultLabels(LabelModeEnum.own);
      final id = await controller.start();

      expect(id, 'abcdef012345');
      final params = sent();
      expect(params.projectId, project.id);
      expect(params.clipId, projectClip.id);
      expect(params.analysisId, 'a1234567');
      expect(params.options.separation, SeparationModeEnum.instruments);
      expect(params.options.hints, ['acoustic_piano', 'drums']);
      expect(params.options.labels, {'acoustic_piano': LabelModeEnum.own});
      expect(params.options.isolator, ModelSizeEnum.small);
      expect(params.options.muscriptor, MuscriptorSizeEnum.medium);
      expect(params.options.fast, isTrue);
    },
  );

  test(
    'given a default labelling '
    'when one instrument is set apart, then back to the default '
    'then it follows the default again',
    () async {
      final controller = controllerFor();
      await controller.init();

      controller.setLabels('acoustic_piano', LabelModeEnum.none);
      var setup = controller.store.state as TranscriptionSetupStoreSetupState;
      expect(setup.sentLabels, {'acoustic_piano': LabelModeEnum.none});
      expect(setup.labels, {'acoustic_piano': LabelModeEnum.none});

      controller.setDefaultLabels(LabelModeEnum.none);
      setup = controller.store.state as TranscriptionSetupStoreSetupState;
      expect(setup.labels, isEmpty);
    },
  );

  test(
    'given a part transcribed raw '
    'when started '
    'then there is no analysis and the engine hears the mix',
    () async {
      when(repository.getInstrumentHints).thenAnswer(
        (_) async => const Result.success([
          InstrumentHintEntity(id: 'synth_lead', name: 'Synth lead'),
        ]),
      );
      final controller = controllerFor(
        separation: SeparationModeEnum.none,
        instruments: const ['synth_lead'],
        analysisId: null,
      );
      await controller.init();

      await controller.start();

      final params = sent();
      expect(params.analysisId, isNull);
      expect(params.options.separation, SeparationModeEnum.none);
      expect(params.options.hints, ['synth_lead']);
      expect(params.options.labels, isEmpty);
      verifyNever(() => repository.analyzeClip(any()));
    },
  );

  test(
    'given a transcription '
    'when cancelled '
    'then the setup is shown again, nothing opened',
    () async {
      final transcription = Completer<Result<SheetEntity>>();
      when(
        () => repository.transcribeClip(any()),
      ).thenAnswer((_) => transcription.future);
      final controller = controllerFor();
      await controller.init();

      final transcribing = controller.start();
      await pumpEventQueue();
      await controller.cancel();
      verify(server.cancelTask).called(1);
      transcription.complete(const Result.failure(TestFailure()));

      expect(await transcribing, isNull);
      expect(
        controller.store.state,
        isA<TranscriptionSetupStoreSetupState>(),
      );
    },
  );

  test(
    'given a transcription that finished before the cancel reached it '
    'then its job is opened anyway',
    () async {
      final transcription = Completer<Result<SheetEntity>>();
      when(
        () => repository.transcribeClip(any()),
      ).thenAnswer((_) => transcription.future);
      final controller = controllerFor();
      await controller.init();

      final transcribing = controller.start();
      await pumpEventQueue();
      await controller.cancel();
      transcription.complete(Result.success(sheet()));

      expect(await transcribing, 'abcdef012345');
    },
  );

  test(
    'given a link without the separation '
    'when it opens '
    'then the link is reported as not valid',
    () async {
      final controller = controllerFor(separation: null);

      await controller.init();

      expect(
        controller.store.state,
        isA<TranscriptionSetupStoreFailureState>().having(
          (state) => state.failure,
          'failure',
          isA<InvalidRouteParamsFailure>(),
        ),
      );
    },
  );

  test(
    'given another GPU task running '
    'when a transcription starts '
    'then it is refused, the running one can be cancelled and it starts after',
    () async {
      when(() => repository.transcribeClip(any())).thenAnswer(
        (_) async => const Result.failure(TestBusyFailure('Reanimate')),
      );
      final controller = controllerFor();
      await controller.init();

      expect(await controller.start(), isNull);
      final busy = controller.store.state as TranscriptionSetupStoreBusyState;
      expect(busy.task, 'Reanimate');

      await controller.cancelRunning();
      verify(server.cancelTask).called(1);
      expect(controller.store.state, isA<TranscriptionSetupStoreBusyState>());

      when(
        () => repository.transcribeClip(any()),
      ).thenAnswer((_) async => Result.success(sheet()));
      expect(await controller.start(), 'abcdef012345');
    },
  );

  test(
    'given a transcription refused as busy '
    'when going back '
    'then the setup is shown as it was',
    () async {
      when(() => repository.transcribeClip(any())).thenAnswer(
        (_) async => const Result.failure(TestBusyFailure('Reanimate')),
      );
      final controller = controllerFor();
      await controller.init();
      final setup = controller.store.state;
      await controller.start();

      controller.backToSetup();

      expect(controller.store.state, same(setup));
    },
  );

  test(
    'given own parts among the instruments '
    'when the transcription starts '
    'then they are sent with their words and labels, any-instrument ones unlabelled',
    () async {
      const guitar = PartRequestEntity(
        id: 'rhythm_guitar',
        name: 'Rhythm guitar',
        prompt: 'the guitar on the left',
        label: 'distorted_electric_guitar',
      );
      const strings = PartRequestEntity(
        id: 'strings',
        name: 'Strings',
        prompt: 'string chords',
        label: null,
      );
      final controller = controllerFor(
        instruments: ['acoustic_piano', 'rhythm_guitar', 'strings'],
        ownParts: [guitar, strings],
      );
      await controller.init();

      final names =
          (controller.store.state as TranscriptionSetupStoreSetupState)
              .instruments
              .map((i) => i.name);
      expect(names.skip(1), ['Rhythm guitar', 'Strings']);
      await controller.start();

      final options = sent().options;
      expect(options.hints, ['acoustic_piano', 'rhythm_guitar', 'strings']);
      expect(options.parts, [guitar, strings]);
      expect(options.labels.keys, ['acoustic_piano', 'rhythm_guitar']);
    },
  );
}

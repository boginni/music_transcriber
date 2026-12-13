import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_detection_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/model_size_enum.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/domain/failures/route_failures.dart';
import 'package:music_transcriber/src/ui/analysis/controllers/analysis_controller.dart';
import 'package:music_transcriber/src/ui/analysis/controllers/analysis_store.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_controller.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_store.dart';

import '../../../fixtures/mocks.dart';
import '../../../fixtures/transcription_fixture.dart';

void main() {
  late MockTranscriptionRepository repository;
  late MockServerRepository server;
  late AnalysisController controller;

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockTranscriptionRepository();
    server = quietServer();
    when(
      () => repository.getProject(any()),
    ).thenAnswer((_) async => Result.success(project));
    when(
      () => repository.addClip(any()),
    ).thenAnswer((_) async => const Result.success(projectClip));
    when(
      () => repository.analyzeClip(any()),
    ).thenAnswer((_) async => const Result.success(detection));
    controller = AnalysisController(
      repository,
      server,
      store: AnalysisStore(),
      statusController: ServerStatusController(
        server,
        store: ServerStatusStore(),
      ),
      projectId: project.id,
      range: clip,
    );
  });

  test(
    'given a part chosen '
    'when analyzed with the detector picked '
    'then its clip is kept and the analysis id handed back',
    () async {
      await controller.init();
      controller.setDetector(ModelSizeEnum.small);
      final states = <AnalysisStoreState>[];
      controller.store.addListener(() => states.add(controller.store.state));

      final id = await controller.analyze();

      expect(id, detection.id);
      expect(states.first, isA<AnalysisStoreDetectingState>());
      expect(controller.store.state, isA<AnalysisStoreSetupState>());
      final added =
          verify(() => repository.addClip(captureAny())).captured.single
              as AddClipParamsEntity;
      expect(added.clip, clip);
      final params =
          verify(() => repository.analyzeClip(captureAny())).captured.single
              as AnalyzeClipParamsEntity;
      expect(params.clipId, projectClip.id);
      expect(params.detector, ModelSizeEnum.small);
    },
  );

  test(
    'given a part being analyzed '
    'when cancelled '
    'then the server is told to stop and the setup is shown again',
    () async {
      final analysis = Completer<Result<InstrumentDetectionEntity>>();
      when(
        () => repository.analyzeClip(any()),
      ).thenAnswer((_) => analysis.future);
      await controller.init();

      final analyzing = controller.analyze();
      await pumpEventQueue();
      await controller.cancel();
      expect(
        (controller.store.state as AnalysisStoreDetectingState).cancelling,
        isTrue,
      );
      verify(server.cancelTask).called(1);

      analysis.complete(const Result.failure(TestFailure()));

      expect(await analyzing, isNull);
      expect(controller.store.state, isA<AnalysisStoreSetupState>());
    },
  );

  test(
    'given a link without the part '
    'when it opens '
    'then the link is reported as not valid',
    () async {
      final invalid = AnalysisController(
        repository,
        server,
        store: AnalysisStore(),
        statusController: controller.statusController,
        projectId: project.id,
        range: null,
      );

      await invalid.init();

      expect(
        invalid.store.state,
        isA<AnalysisStoreFailureState>().having(
          (state) => state.failure,
          'failure',
          isA<InvalidRouteParamsFailure>(),
        ),
      );
    },
  );
}

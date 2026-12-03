import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_detection_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_hint_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode.dart';
import 'package:music_transcriber/src/ui/instruments/controllers/instruments_controller.dart';
import 'package:music_transcriber/src/ui/instruments/controllers/instruments_store.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_controller.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_store.dart';

import '../../../fixtures/mocks.dart';
import '../../../fixtures/transcription_fixture.dart';

void main() {
  late MockTranscriptionRepository repository;

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockTranscriptionRepository();
    when(
      () => repository.getProject(any()),
    ).thenAnswer((_) async => Result.success(project));
    when(
      () => repository.getAnalysis(project.id, 'a1234567'),
    ).thenAnswer((_) async => const Result.success(detection));
  });

  InstrumentsController controllerFor({
    ClipEntity? range,
    String? analysisId,
  }) => InstrumentsController(
    repository,
    store: InstrumentsStore(),
    playerController: PlayerController(silentAudio(), store: PlayerStore()),
    projectId: project.id,
    range: range,
    analysisId: analysisId,
  );

  InstrumentsStoreSuccessState success(InstrumentsController controller) =>
      controller.store.state as InstrumentsStoreSuccessState;

  test(
    'given a saved analysis '
    'when its instruments open '
    'then its clip is used and the suggested ones are ticked',
    () async {
      final controller = controllerFor(analysisId: 'a1234567');

      await controller.init();

      final state = success(controller);
      expect(state.range.start, projectClip.start);
      expect(state.range.end, projectClip.end);
      expect(state.chosen, {'acoustic_piano', 'drums'});
      expect(state.separation, SeparationMode.instruments);
    },
  );

  test(
    'given the instruments offered '
    'when some are chosen '
    'then they are sent in detection order',
    () async {
      final controller = controllerFor(analysisId: 'a1234567');
      await controller.init();

      controller
        ..choose('acoustic_piano', chosen: false)
        ..choose('cello', chosen: true)
        ..choose('acoustic_piano', chosen: true);

      expect(success(controller).sentInDetectionOrder, [
        'acoustic_piano',
        'drums',
        'cello',
      ]);
    },
  );

  test(
    'given no analysis '
    'when the instruments are chosen by hand '
    'then every known instrument is offered, none ticked',
    () async {
      when(repository.getInstrumentHints).thenAnswer(
        (_) async => const Result.success([
          InstrumentHintEntity(id: 'violin', name: 'Violin'),
          InstrumentHintEntity(id: 'voice', name: 'Voice'),
        ]),
      );
      final controller = controllerFor(range: clip);

      await controller.init();

      final state = success(controller);
      expect(state.detection.manual, isTrue);
      expect(state.detection.instruments.map((i) => i.id), [
        'violin',
        'voice',
      ]);
      expect(state.chosen, isEmpty);
      expect(state.range, clip);
    },
  );

  test(
    'given a recommendation '
    'when the instruments open '
    'then its instruments are ticked',
    () async {
      when(
        () => repository.getAnalysis(project.id, 'a1234567'),
      ).thenAnswer(
        (_) async => const Result.success(
          InstrumentDetectionEntity(
            id: 'a1234567',
            title: 'song',
            duration: Duration(minutes: 1),
            clipId: 'c1234567',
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
      final controller = controllerFor(analysisId: 'a1234567');

      await controller.init();

      expect(success(controller).chosen, {'synth_lead', 'electric_bass'});
      expect(success(controller).separation, SeparationMode.instruments);
    },
  );

  test(
    'given a link with neither a part nor an analysis '
    'when it opens '
    'then the link is reported as not valid',
    () async {
      final controller = controllerFor();

      await controller.init();

      expect(controller.store.state, isA<InstrumentsStoreInvalidParamsState>());
    },
  );
}

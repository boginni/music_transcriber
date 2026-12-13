import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/domain/failures/route_failures.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_controller.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_store.dart';
import 'package:music_transcriber/src/ui/project/controllers/project_controller.dart';
import 'package:music_transcriber/src/ui/project/controllers/project_store.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_controller.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_store.dart';

import '../../../fixtures/mocks.dart';
import '../../../fixtures/transcription_fixture.dart';

void main() {
  late MockTranscriptionRepository repository;
  late MockAudioRepository audio;

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockTranscriptionRepository();
    audio = silentAudio();
    when(
      () => repository.getProject(any()),
    ).thenAnswer((_) async => Result.success(project));
  });

  ProjectController controllerFor({
    String? projectId = 'fedcba987654',
    ClipEntity? selection,
  }) => ProjectController(
    repository,
    store: ProjectStore(),
    playerController: PlayerController(audio, store: PlayerStore()),
    statusController: ServerStatusController(
      quietServer(),
      store: ServerStatusStore(),
    ),
    projectId: projectId,
    initialSelection: selection,
  );

  ProjectStoreSuccessState success(ProjectController controller) =>
      controller.store.state as ProjectStoreSuccessState;

  test(
    'given a project link '
    'when it opens '
    'then the whole recording is selected and ready to listen to',
    () async {
      final controller = controllerFor();

      await controller.init();

      expect(success(controller).selection, project.recording.whole);
      verify(() => audio.loadRecording(project.url)).called(1);
    },
  );

  test(
    'given a link with a part of the recording '
    'when it opens '
    'then that part is selected',
    () async {
      final controller = controllerFor(selection: clip);

      await controller.init();

      expect(success(controller).selection, clip);
    },
  );

  test(
    'given a link without a project '
    'when it opens '
    'then the link is reported as not valid',
    () async {
      final controller = controllerFor(projectId: null);

      await controller.init();

      expect(
        controller.store.state,
        isA<ProjectStoreFailureState>().having(
          (state) => state.failure,
          'failure',
          isA<InvalidRouteParamsFailure>(),
        ),
      );
      verifyNever(() => repository.getProject(any()));
    },
  );

  test(
    'given a drag shorter than the minimum '
    'when selecting '
    'then the part is widened to the minimum',
    () async {
      final controller = controllerFor();
      await controller.init();

      controller.selectBetween(
        const Duration(seconds: 10),
        const Duration(seconds: 9),
      );

      expect(
        success(controller).selection,
        const ClipEntity(
          start: Duration(seconds: 9),
          end: Duration(seconds: 11),
        ),
      );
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
      ).thenAnswer((_) async => Result.success(project.transcriptions.single));
      when(
        () => repository.deleteJob(any()),
      ).thenAnswer((_) async => const Result.success());
      final controller = controllerFor();
      await controller.init();
      controller.select(clip);

      await controller.renameClip(projectClip.id, 'chorus');
      await controller.deleteAnalysis('a1234567');
      await controller.renameTranscription('abcdef012345', 'violin only');
      await controller.deleteTranscription('abcdef012345');

      verify(
        () => repository.renameClip(project.id, projectClip.id, 'chorus'),
      ).called(1);
      verify(() => repository.deleteAnalysis(project.id, 'a1234567')).called(1);
      verify(
        () => repository.renameJob('abcdef012345', 'violin only'),
      ).called(1);
      verify(() => repository.deleteJob('abcdef012345')).called(1);
      verify(() => repository.getProject(project.id)).called(5);
      expect(success(controller).selection, clip);
      verify(() => audio.loadRecording(project.url)).called(1);
    },
  );

  test(
    'given an open project '
    'when it is deleted '
    'then the server deletes it and the player is emptied',
    () async {
      when(
        () => repository.deleteProject(project.id),
      ).thenAnswer((_) async => const Result.success());
      final controller = controllerFor();
      await controller.init();

      expect(await controller.delete(), isTrue);

      verify(() => repository.deleteProject(project.id)).called(1);
      expect(controller.playerController.store.state.isEmpty, isTrue);
    },
  );

  test(
    'given the server fails '
    'when the project opens '
    'then the failure is shown and reported',
    () async {
      when(
        () => repository.getProject(any()),
      ).thenAnswer((_) async => const Result.failure(TestFailure()));
      final controller = controllerFor();

      await expectLater(controller.load(), throwsA(isA<TestFailure>()));

      expect(controller.store.state, isA<ProjectStoreFailureState>());
    },
  );
}

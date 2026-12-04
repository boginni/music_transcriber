import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/picked_file_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/project_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/ui/projects/controllers/projects_controller.dart';
import 'package:music_transcriber/src/ui/projects/controllers/projects_store.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_process_controller.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_process_store.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_controller.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_store.dart';

import '../../../fixtures/mocks.dart';
import '../../../fixtures/transcription_fixture.dart';

class MockProjectSummaryEntity extends Mock implements ProjectSummaryEntity {}

void main() {
  late MockTranscriptionRepository repository;
  late MockDeviceRuntimeRepository runtime;
  late ProjectsController controller;

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockTranscriptionRepository();
    runtime = MockDeviceRuntimeRepository();
    controller = ProjectsController(
      repository,
      runtime,
      store: ProjectsStore(),
      statusController: ServerStatusController(
        quietServer(),
        store: ServerStatusStore(),
      ),
      processController: ServerProcessController(
        quietServerProcess(),
        store: ServerProcessStore(),
      ),
    );
  });

  test(
    'given projects '
    'when the screen initializes '
    'then it shows them',
    () async {
      final projects = [MockProjectSummaryEntity()];
      when(
        repository.getProjects,
      ).thenAnswer((_) async => Result.success(projects));

      await controller.init();

      final state = controller.store.state;
      expect(state, isA<ProjectsStoreSuccessState>());
      expect((state as ProjectsStoreSuccessState).projects, projects);
    },
  );

  test(
    'given no projects '
    'when loading '
    'then the list is empty',
    () async {
      when(repository.getProjects).thenAnswer(
        (_) async => const Result.success(<ProjectSummaryEntity>[]),
      );

      await controller.load();

      expect(controller.store.state, isA<ProjectsStoreEmptyState>());
    },
  );

  test(
    'given the server is down '
    'when loading '
    'then the failure is shown and reported',
    () async {
      when(
        repository.getProjects,
      ).thenAnswer((_) async => const Result.failure(TestFailure()));

      await expectLater(controller.load(), throwsA(isA<TestFailure>()));

      expect(controller.store.state, isA<ProjectsStoreFailureState>());
    },
  );

  test(
    'given a project '
    'when it is deleted '
    'then the server deletes it and the list reloads',
    () async {
      when(
        () => repository.deleteProject('p1'),
      ).thenAnswer((_) async => const Result.success());
      when(repository.getProjects).thenAnswer(
        (_) async => const Result.success(<ProjectSummaryEntity>[]),
      );

      await controller.delete('p1');

      verify(() => repository.deleteProject('p1')).called(1);
      expect(controller.store.state, isA<ProjectsStoreEmptyState>());
    },
  );

  test(
    'given a picked file '
    'when it becomes a project '
    'then its title shows while it is made and its id is handed back',
    () async {
      const file = PickedFileEntity(path: '/a/song.mp3', name: 'song.mp3');
      when(
        () => runtime.pickFile(
          label: any(named: 'label'),
          extensions: any(named: 'extensions'),
        ),
      ).thenAnswer((_) async => const Result.success(file));
      when(
        () => repository.createProject(any()),
      ).thenAnswer((_) async => Result.success(project));
      final states = <ProjectsStoreState>[];
      controller.store.addListener(() => states.add(controller.store.state));

      final id = await controller.create(fileTypeLabel: 'Audio');

      expect(id, project.id);
      expect(states.single, isA<ProjectsStoreCreatingState>());
      final params =
          verify(() => repository.createProject(captureAny())).captured.single
              as CreateProjectParamsEntity;
      expect(params.file, file);
    },
  );

  test(
    'given the file picker is closed '
    'when creating a project '
    'then nothing is made',
    () async {
      when(
        () => runtime.pickFile(
          label: any(named: 'label'),
          extensions: any(named: 'extensions'),
        ),
      ).thenAnswer((_) async => const Result.success(null));

      expect(await controller.create(fileTypeLabel: 'Audio'), isNull);

      verifyNever(() => repository.createProject(any()));
    },
  );
}

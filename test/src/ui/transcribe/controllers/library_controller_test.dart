import 'package:music_transcriber/src/domain/dto/entities/transcription/project_entity.dart';
import 'package:music_transcriber/src/domain/repositories/transcription_repository.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/library_controller.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/library_store.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';

class MockTranscriptionRepository extends Mock
    implements TranscriptionRepository {}

class MockProjectSummaryEntity extends Mock implements ProjectSummaryEntity {}

void main() {
  late MockTranscriptionRepository repository;
  late LibraryController controller;

  setUp(() {
    repository = MockTranscriptionRepository();
    controller = LibraryController(repository, store: LibraryStore());
  });

  test(
    'given projects '
    'when the library initializes '
    'then it shows them',
    () async {
      final projects = [MockProjectSummaryEntity()];
      when(
        repository.getProjects,
      ).thenAnswer((_) async => Result.success(projects));

      await controller.init();

      final state = controller.store.state;
      expect(state, isA<LibrarySuccessState>());
      expect((state as LibrarySuccessState).projects, projects);
    },
  );

  test(
    'given no projects '
    'when loading '
    'then the library is empty',
    () async {
      when(repository.getProjects).thenAnswer(
        (_) async => const Result.success(<ProjectSummaryEntity>[]),
      );

      await controller.load();

      expect(controller.store.state, isA<LibraryEmptyState>());
    },
  );

  test(
    'given the server is down '
    'when loading '
    'then the failure is shown and reported',
    () async {
      when(repository.getProjects).thenAnswer(
        (_) async => const Result.failure(TestFailure()),
      );

      await expectLater(controller.load(), throwsA(isA<TestFailure>()));

      expect(controller.store.state, isA<LibraryFailureState>());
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
      expect(controller.store.state, isA<LibraryEmptyState>());
    },
  );
}

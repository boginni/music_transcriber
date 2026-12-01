import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_job_entity.dart';
import 'package:music_transcriber/src/domain/repositories/transcription_repository.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/library_controller.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/library_store.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';

class MockTranscriptionRepository extends Mock
    implements TranscriptionRepository {}

class MockTranscriptionJobEntity extends Mock
    implements TranscriptionJobEntity {}

void main() {
  late MockTranscriptionRepository repository;
  late LibraryController controller;

  setUp(() {
    repository = MockTranscriptionRepository();
    controller = LibraryController(repository, store: LibraryStore());
  });

  test(
    'given saved jobs '
    'when the library initializes '
    'then it shows them',
    () async {
      final jobs = [MockTranscriptionJobEntity()];
      when(repository.getJobs).thenAnswer((_) async => Result.success(jobs));

      await controller.init();

      final state = controller.store.state;
      expect(state, isA<LibrarySuccessState>());
      expect((state as LibrarySuccessState).jobs, jobs);
    },
  );

  test(
    'given no saved jobs '
    'when loading '
    'then the library is empty',
    () async {
      when(repository.getJobs).thenAnswer(
        (_) async => const Result.success(<TranscriptionJobEntity>[]),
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
      when(repository.getJobs).thenAnswer(
        (_) async => const Result.failure(TestFailure()),
      );

      await expectLater(controller.load(), throwsA(isA<TestFailure>()));

      expect(controller.store.state, isA<LibraryFailureState>());
    },
  );
}

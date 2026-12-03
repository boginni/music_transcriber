import 'package:music_transcriber/src/domain/dto/entities/transcription/project_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/sheet_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_job_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/external/datasources/transcription_datasource.dart';
import 'package:music_transcriber/src/external/repositories/transcription_repository_impl.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';

class MockTranscriptionDatasource extends Mock
    implements TranscriptionDatasource {}

class MockSheetEntity extends Mock implements SheetEntity {}

class MockTranscriptionJobEntity extends Mock
    implements TranscriptionJobEntity {}

class MockProjectSummaryEntity extends Mock implements ProjectSummaryEntity {}

void main() {
  late MockTranscriptionDatasource datasource;
  late TranscriptionRepositoryImpl repository;

  setUp(() {
    datasource = MockTranscriptionDatasource();
    repository = TranscriptionRepositoryImpl(datasource);
  });

  group('getProjects', () {
    test(
      'given projects '
      'when getProjects is called '
      'then returns them',
      () async {
        final projects = [MockProjectSummaryEntity()];
        when(datasource.getProjects).thenAnswer((_) async => projects);

        final result = await repository.getProjects();

        expect(result.isSuccess, isTrue);
        expect(result.success, projects);
      },
    );

    test(
      'given a datasource exception '
      'when getProjects is called '
      'then returns a failure Result',
      () async {
        when(datasource.getProjects).thenThrow(const TestFailure());

        final result = await repository.getProjects();

        expect(result.isFailure, isTrue);
        expect(result.failure, isA<TestFailure>());
      },
    );
  });

  group('rescore', () {
    const params = RescoreParamsEntity(
      jobId: 'j',
      partIds: ['piano'],
      simplify: false,
    );

    test(
      'given valid params '
      'when rescore is called '
      'then returns the new sheet',
      () async {
        final sheet = MockSheetEntity();
        when(() => datasource.rescore(params)).thenAnswer((_) async => sheet);

        final result = await repository.rescore(params);

        expect(result.success, sheet);
        verify(() => datasource.rescore(params)).called(1);
      },
    );

    test(
      'given a non-failure exception '
      'when rescore is called '
      'then wraps it in an UnknownFailure',
      () async {
        when(() => datasource.rescore(params)).thenThrow(StateError('boom'));

        final result = await repository.rescore(params);

        expect(result.failure, isA<UnknownFailure>());
      },
    );
  });

  group('deleteJob', () {
    test(
      'given an existing job '
      'when deleteJob is called '
      'then succeeds',
      () async {
        when(() => datasource.deleteJob('j')).thenAnswer((_) async {});

        final result = await repository.deleteJob('j');

        expect(result.isSuccess, isTrue);
        verify(() => datasource.deleteJob('j')).called(1);
      },
    );
  });
}

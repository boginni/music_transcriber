import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/server_process_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/server_process_phase_enum.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_process_controller.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_process_store.dart';

import '../../../fixtures/mocks.dart';

void main() {
  late MockServerProcessRepository repository;
  late ServerProcessStore store;
  late ServerProcessController controller;

  setUp(() {
    repository = MockServerProcessRepository();
    store = ServerProcessStore();
    controller = ServerProcessController(repository, store: store);
  });

  test(
    'given a server that starts, then exits on its own '
    'when the controller watches it '
    'then the store follows, keeping the exit code and the log',
    () async {
      final processes = StreamController<ServerProcessEntity>();
      when(repository.watch).thenAnswer((_) => processes.stream);

      controller.connect();
      processes.add(
        const ServerProcessEntity(phase: ServerProcessPhaseEnum.starting),
      );
      await pumpEventQueue();
      expect(store.state, isA<ServerProcessStoreStartingState>());
      processes.add(
        const ServerProcessEntity(phase: ServerProcessPhaseEnum.running),
      );
      await pumpEventQueue();
      expect(store.state, isA<ServerProcessStoreRunningState>());
      processes.add(
        const ServerProcessEntity(
          phase: ServerProcessPhaseEnum.exited,
          exitCode: 1,
          log: ['ModuleNotFoundError: torch'],
        ),
      );
      await pumpEventQueue();

      final exited = store.state as ServerProcessStoreExitedState;
      expect(exited.code, 1);
      expect(exited.log, ['ModuleNotFoundError: torch']);
      controller.disconnect();
      await processes.close();
    },
  );

  test(
    'given the server can not be launched '
    'when starting it '
    'then the failure is thrown for the global handler',
    () async {
      when(repository.start).thenAnswer(
        (_) async => const Result.failure(TestFailure()),
      );

      await expectLater(controller.start, throwsA(isA<TestFailure>()));
    },
  );

  test(
    'given a running server '
    'when restarting and stopping it '
    'then the repository is asked to',
    () async {
      when(
        repository.restart,
      ).thenAnswer((_) async => const Result.success(null));
      when(repository.stop).thenAnswer((_) async => const Result.success(null));

      await controller.restart();
      await controller.stop();

      verify(repository.restart).called(1);
      verify(repository.stop).called(1);
    },
  );
}

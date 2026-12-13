import 'package:dio/dio.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/domain/failures/server_busy_failure.dart';
import 'package:music_transcriber/src/external/interceptors/dio_failure_handling_interceptor.dart';

class _Handler extends ErrorInterceptorHandler {
  DioException? passed;

  @override
  void next(DioException err) => passed = err;
}

DioException _answer(int status, Object data) {
  final request = RequestOptions(path: '/projects/p/clips/c/transcribe');
  return DioException(
    requestOptions: request,
    response: Response(requestOptions: request, statusCode: status, data: data),
    type: DioExceptionType.badResponse,
  );
}

void main() {
  DioException handled(DioException err) {
    final handler = _Handler();
    DioFailureHandlingInterceptor(baseUrl: '').onError(err, handler);
    return handler.passed!;
  }

  test(
    'given the server is busy with another task '
    'when it refuses a request '
    'then the failure names the running task',
    () {
      final failure = handled(
        _answer(409, {'detail': 'The GPU is busy with: Song', 'task': 'Song'}),
      );

      expect(failure, isA<ServerBusyFailure>());
      expect((failure as ServerBusyFailure).task, 'Song');
    },
  );

  test(
    'given a cancelled task '
    'when its request ends with 409 '
    'then it is a plain server failure',
    () {
      final failure = handled(_answer(409, {'detail': 'Song: cancelled'}));

      expect(failure, isNot(isA<ServerBusyFailure>()));
      expect(failure, isA<ClientServerFailure>());
    },
  );
}

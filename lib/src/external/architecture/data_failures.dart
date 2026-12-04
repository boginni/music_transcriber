import 'package:dio/dio.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/failures/server_busy_failure.dart';

class DioClientServerFailure extends DioException
    implements ClientServerFailure {
  DioClientServerFailure({
    required super.requestOptions,
    required super.response,
    required super.stackTrace,
  });

  @override
  bool get isFatal => true;

  @override
  String toString() {
    return 'ServerFailure: ${requestOptions.uri} | ${response?.statusCode} | ${response?.data}';
  }

  @override
  Never throwError() => resultThrowError(this);
}

class DioTimeoutFailure extends DioException implements TimeoutFailure {
  DioTimeoutFailure({
    required super.requestOptions,
    required super.response,
    required super.stackTrace,
  });

  @override
  bool get isFatal => true;

  @override
  String toString() {
    return 'DioTimeoutFailure: ${requestOptions.uri} | ${response?.statusCode} | ${response?.data}';
  }

  @override
  Never throwError() => resultThrowError(this);
}

class DioServerBusyFailure extends DioException implements ServerBusyFailure {
  DioServerBusyFailure({
    required super.requestOptions,
    required super.response,
    required super.stackTrace,
    required this.task,
  });

  @override
  final String task;

  @override
  bool get isFatal => false;

  @override
  String toString() => 'ServerBusyFailure: ${requestOptions.uri} | $task';

  @override
  Never throwError() => resultThrowError(this);
}

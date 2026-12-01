import 'package:dio/dio.dart';

import '../../domain/environment.dart';
import '../architecture/data_failures.dart';

class DioFailureHandlingInterceptor extends Interceptor {
  DioFailureHandlingInterceptor({
    this.baseUrl = Environment.baseUrl,
    this.receiveTimeout = const Duration(seconds: 7),
  });

  final String baseUrl;

  /// How long the server may take to answer.
  final Duration receiveTimeout;

  bool validateStatus(int? status) {
    return status != null && (status >= 200 && status < 300);
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    super.onRequest(
      options.copyWith(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: receiveTimeout,
        sendTimeout: const Duration(seconds: 5),
      ),
      handler,
    );
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final timout = [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ];

    if (timout.contains(err.type)) {
      final timeoutFailure = DioTimeoutFailure(
        requestOptions: err.requestOptions,
        response: err.response,
        stackTrace: err.stackTrace,
      );

      return handler.next(timeoutFailure);
    }

    final failure = DioClientServerFailure(
      requestOptions: err.requestOptions,
      response: err.response,
      stackTrace: err.stackTrace,
    );

    handler.next(
      failure,
    );
  }
}

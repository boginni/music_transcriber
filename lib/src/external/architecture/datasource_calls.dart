import 'package:error_handler_with_result/error_handler_with_result.dart';

/// Returns what [call] returned, or the [Failure] it threw.
Future<Result<T>> resultOf<T>(Future<T> Function() call) async {
  try {
    return Result.success(await call());
  } catch (e, s) {
    return Result.failureFromCatch(e, s);
  }
}

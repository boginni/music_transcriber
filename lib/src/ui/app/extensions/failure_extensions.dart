import 'package:app_l10n/app_l10n.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/environment.dart';
import '../../../domain/failures/server_busy_failure.dart';

extension FailureL10n on Failure {
  String message(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      TimeoutFailure() => l10n.server_response_took_too_long,
      ServerBusyFailure(:final task) => l10n.x_is_already_running_on_the_gpu(
        task,
      ),
      ClientServerFailure() => l10n.x_is_the_transcription_server_running_at_y(
        toString(),
        Environment.transcriberUrl,
      ),
      _ => '${l10n.unknown_error}: $this',
    };
  }
}

import 'package:app_l10n/app_l10n.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/environment_settings.dart';
import '../../../domain/failures/route_failures.dart';
import '../../../domain/failures/server_busy_failure.dart';

extension FailureL10n on Failure {
  String message(BuildContext context) {
    final l10n = context.l10n;

    return switch (this) {
      InvalidRouteParamsFailure() => l10n.this_link_is_not_valid,
      TimeoutFailure() => l10n.server_response_took_too_long,
      ServerBusyFailure(:final task) => l10n.x_is_already_running_on_the_gpu(
        task,
      ),
      ClientServerFailure() => l10n.x_is_the_transcription_server_running_at_y(
        toString(),
        const EnvironmentSettings().transcriberUrl,
      ),
      _ => '${l10n.unknown_error}: $this',
    };
  }
}

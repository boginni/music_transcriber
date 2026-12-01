import 'package:app_l10n/app_l10n.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/material.dart';

import '../../../domain/environment.dart';
import '../../app/extensions/context_extensions.dart';

/// Why the last action failed.
class TranscribeFailureComponent extends StatelessWidget {
  const TranscribeFailureComponent({super.key, required this.failure});

  final Failure failure;

  static String message(BuildContext context, Failure failure) {
    final l10n = context.l10n;
    return switch (failure) {
      TimeoutFailure() => l10n.server_response_took_too_long,
      ClientServerFailure() => l10n.transcriber_unreachable(
        failure.toString(),
        Environment.transcriberUrl,
      ),
      _ => '${l10n.unknown_error}: $failure',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const .all(24),
        child: SelectableText(
          message(context, failure),
          style: TextStyle(color: context.colorScheme.error),
        ),
      ),
    );
  }
}

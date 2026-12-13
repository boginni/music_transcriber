import 'package:app_l10n/app_l10n.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/material.dart';
import '../../../domain/failures/server_busy_failure.dart';
import '../../app/extensions/context_extensions.dart';

class LabFailureNoticeComponent extends StatelessWidget {
  const LabFailureNoticeComponent({
    super.key,
    required this.failure,
    required this.onCancelRunning,
  });

  final Failure failure;
  final VoidCallback onCancelRunning;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final failure = this.failure;

    if (failure is ServerBusyFailure) {
      return Padding(
        padding: const .fromLTRB(24, 8, 24, 0),
        child: Row(
          spacing: 8,
          children: [
            Flexible(
              child: Text(
                l10n.x_is_already_running_on_the_gpu(failure.task),
                style: TextStyle(color: context.colorScheme.error),
              ),
            ),
            TextButton.icon(
              key: const ValueKey('lab-cancel-running'),
              onPressed: onCancelRunning,
              icon: const Icon(Icons.close),
              label: Text(l10n.cancel_it),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const .fromLTRB(24, 8, 24, 0),
      child: Text(
        failure.toString(),
        style: TextStyle(color: context.colorScheme.error),
      ),
    );
  }
}

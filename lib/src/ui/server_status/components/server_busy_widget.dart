import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/task_progress_extensions.dart';
import 'gpu_status_widget.dart';

class ServerBusyWidget extends StatelessWidget {
  const ServerBusyWidget({
    super.key,
    required this.task,
    required this.status,
    required this.cancelling,
    required this.onCancel,
    required this.onRetry,
    required this.onBack,
  });

  final String task;
  final ServerStatusEntity? status;
  final bool cancelling;
  final VoidCallback onCancel;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final running = status?.task;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const .all(24),
          child: Column(
            mainAxisSize: .min,
            spacing: 12,
            children: [
              Text(
                running == null
                    ? l10n.the_gpu_is_free_now
                    : l10n.x_is_already_running_on_the_gpu(running.title),
                style: context.textTheme.titleMedium,
                textAlign: .center,
              ),
              if (running != null) ...[
                LinearProgressIndicator(value: running.fraction),
                Text(running.label(context)),
              ] else
                Text(l10n.x_ended_or_was_cancelled(task)),
              GpuStatusWidget(status: status),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton(onPressed: onBack, child: Text(l10n.back)),
                  if (running != null)
                    OutlinedButton.icon(
                      key: const ValueKey('cancel-running'),
                      onPressed: cancelling ? null : onCancel,
                      icon: cancelling
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.close),
                      label: Text(
                        cancelling ? l10n.cancelling : l10n.cancel_it,
                      ),
                    ),
                  FilledButton(
                    key: const ValueKey('retry-when-free'),
                    onPressed: running == null ? onRetry : null,
                    child: Text(l10n.try_again),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

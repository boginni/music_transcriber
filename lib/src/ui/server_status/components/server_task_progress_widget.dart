import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../app/extensions/context_extensions.dart';
import 'gpu_status_widget.dart';
import 'task_progress_widget.dart';

class ServerTaskProgressWidget extends StatelessWidget {
  const ServerTaskProgressWidget({
    super.key,
    required this.title,
    required this.status,
    required this.cancelling,
    required this.onCancel,
    this.outline,
  });

  final String title;
  final ServerStatusEntity? status;
  final bool cancelling;
  final VoidCallback onCancel;
  final String? outline;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final task = status?.task;
    final outline = this.outline;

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
                title,
                style: context.textTheme.titleMedium,
                textAlign: .center,
              ),
              if (task == null) ...[
                const LinearProgressIndicator(),
                if (outline != null) Text(outline),
              ] else
                TaskProgressWidget(task: task),
              const SizedBox(height: 8),
              GpuStatusWidget(status: status),
              OutlinedButton.icon(
                onPressed: cancelling ? null : onCancel,
                icon: cancelling
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.close),
                label: Text(cancelling ? l10n.cancelling : l10n.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

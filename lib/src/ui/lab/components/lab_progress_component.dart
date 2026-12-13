import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';

class LabProgressComponent extends StatelessWidget {
  const LabProgressComponent({
    super.key,
    required this.status,
    required this.cancelling,
    required this.onCancel,
  });

  final ServerStatusEntity? status;
  final bool cancelling;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final task = status?.task;
    final steps = task?.steps ?? 0;
    final done = task == null || steps == 0
        ? null
        : ((task.step + task.fraction) / steps).clamp(0.0, 1.0);
    final partName = task?.partName;

    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 4,
            children: [
              Text(
                task == null || partName == null
                    ? l10n.extracting
                    : l10n.extracting_x_y_of_z(partName, task.step + 1, steps),
              ),
              LinearProgressIndicator(value: done),
            ],
          ),
        ),
        OutlinedButton(
          key: const ValueKey('lab-cancel'),
          onPressed: cancelling ? null : onCancel,
          child: Text(cancelling ? l10n.cancelling : l10n.cancel),
        ),
      ],
    );
  }
}

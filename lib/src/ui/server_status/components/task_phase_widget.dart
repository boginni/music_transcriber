import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../../domain/dto/entities/transcription/task_phase_enum.dart';
import '../../app/extensions/context_extensions.dart';

class TaskPhaseWidget extends StatelessWidget {
  const TaskPhaseWidget({
    super.key,
    required this.phase,
  });

  final TaskPhaseEntity phase;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Column(
      crossAxisAlignment: .stretch,
      spacing: 4,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(switch (phase.phase) {
                TaskPhaseEnum.isolate => l10n.isolating,
                TaskPhaseEnum.transcribe => l10n.transcribing,
              }, style: context.textTheme.labelLarge),
            ),
            Text(
              l10n.x_of_y(phase.done, phase.total),
              style: context.textTheme.labelMedium,
            ),
          ],
        ),
        LinearProgressIndicator(
          key: ValueKey('phase-${phase.phase.name}'),
          value: phase.fraction,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          color: phase.phase == TaskPhaseEnum.isolate
              ? context.colorScheme.tertiary
              : context.colorScheme.primary,
        ),
      ],
    );
  }
}

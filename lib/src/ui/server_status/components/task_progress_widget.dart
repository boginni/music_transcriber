import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/task_progress_extensions.dart';
import 'task_phase_widget.dart';

class TaskProgressWidget extends StatelessWidget {
  const TaskProgressWidget({
    super.key,
    required this.task,
  });

  final TaskProgressEntity task;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final remaining = task.remaining;
    final elapsed = task.elapsed.clockTime;
    final loading = task.loadingModel;
    final model = task.model;

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Row(
          spacing: 8,
          children: [
            if (loading != null)
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            Expanded(
              child: Text(
                loading != null ? l10n.loading_x(loading) : task.label(context),
                style: context.textTheme.bodyLarge,
              ),
            ),
            Text('${(task.fraction * 100).round()}%'),
          ],
        ),
        if (model != null)
          Text(
            key: const ValueKey('model-activity'),
            model.loading
                ? l10n.loading_x_y_of_vram(model.name, model.memory)
                : l10n.x_working_y_of_vram(model.name, model.memory),
            style: context.textTheme.bodySmall,
          ),
        if (task.phases.isEmpty)
          LinearProgressIndicator(
            value: task.fraction,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          )
        else
          for (final phase in task.phases) TaskPhaseWidget(phase: phase),
        Row(
          children: [
            Expanded(
              child: Text(
                remaining == null
                    ? l10n.x_elapsed(elapsed)
                    : l10n.x_elapsed_about_y_left(elapsed, remaining.clockTime),
                style: context.textTheme.bodySmall,
              ),
            ),
            Text(
              l10n.step_x_of_y(task.step, task.steps),
              style: context.textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }
}

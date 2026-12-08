import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../../domain/dto/entities/transcription/task_phase_enum.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/task_progress_extensions.dart';
import 'gpu_status_widget.dart';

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
                if (outline case final outline?) Text(outline),
              ] else
                ..._task(context, task),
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

  List<Widget> _task(BuildContext context, TaskProgressEntity task) {
    final l10n = context.l10n;
    final remaining = task.remaining;
    final elapsed = task.elapsed.clockTime;
    final loading = task.loadingModel;
    return [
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
      if (task.model case final model?)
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
        for (final phase in task.phases) _phase(context, phase),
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
    ];
  }

  Widget _phase(BuildContext context, TaskPhaseEntity phase) {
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

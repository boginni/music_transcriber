import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../app/extensions/context_extensions.dart';
import 'gpu_status_component.dart';
import 'task_progress_l10n.dart';

/// Shown while the server works: transcribing (minutes), finding the
/// instruments (seconds) or loading a sheet. With the server's live status
/// it shows the current step, a progress bar and the time left.
class TranscribeProgressComponent extends StatelessWidget {
  const TranscribeProgressComponent({
    super.key,
    this.title,
    this.options,
    this.detecting = false,
    this.status,
  });

  /// The recording's; null: just loading a sheet.
  final String? title;

  /// The transcription's (outlines its steps until the server reports).
  final TranscriptionOptionsEntity? options;

  /// Finding the instruments rather than transcribing.
  final bool detecting;

  /// Live from the server; null when not connected.
  final ServerStatusEntity? status;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = this.title;
    if (title == null) {
      return Center(
        child: Column(
          mainAxisSize: .min,
          spacing: 16,
          children: [
            const CircularProgressIndicator(),
            Text(l10n.loading_sheet),
          ],
        ),
      );
    }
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
                detecting
                    ? l10n.detecting_x(title)
                    : l10n.transcribing_x(title),
                style: context.textTheme.titleMedium,
                textAlign: .center,
              ),
              if (task == null) ...[
                const LinearProgressIndicator(),
                if (options case final options?)
                  Text(_outline(context, options)),
              ] else
                ..._task(context, task),
              const SizedBox(height: 8),
              GpuStatusComponent(status: status),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _task(BuildContext context, TaskProgressEntity task) {
    final l10n = context.l10n;
    final remaining = task.remaining;
    final elapsed = formatDuration(task.elapsed);
    return [
      LinearProgressIndicator(
        value: task.fraction,
        minHeight: 8,
        borderRadius: BorderRadius.circular(4),
      ),
      Row(
        children: [
          Expanded(
            child: Text(
              task.label(context),
              style: context.textTheme.bodyLarge,
            ),
          ),
          Text('${(task.fraction * 100).round()}%'),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: Text(
              remaining == null
                  ? l10n.time_elapsed(elapsed)
                  : l10n.time_elapsed_remaining(
                      elapsed,
                      formatDuration(remaining),
                    ),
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

  String _outline(BuildContext context, TranscriptionOptionsEntity options) {
    final l10n = context.l10n;
    return [
      ...switch (options.separation) {
        SeparationMode.none => const <String>[],
        SeparationMode.stems => [l10n.step_separating],
        SeparationMode.instruments => [l10n.step_isolating],
      },
      if (options.engine == TranscriptionEngine.muscriptor)
        l10n.step_muscriptor(options.fast ? 15 : 35)
      else
        l10n.step_piano,
    ].join(l10n.steps_then);
  }
}

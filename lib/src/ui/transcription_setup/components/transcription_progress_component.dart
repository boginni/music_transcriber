import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../../domain/dto/entities/transcription/transcription_engine_enum.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../server_status/components/server_task_progress_widget.dart';

class TranscriptionProgressComponent extends StatelessWidget {
  const TranscriptionProgressComponent({
    super.key,
    required this.title,
    required this.options,
    required this.status,
    required this.cancelling,
    required this.onCancel,
  });

  final String title;
  final TranscriptionOptionsEntity options;
  final ServerStatusEntity? status;
  final bool cancelling;
  final VoidCallback onCancel;

  String _outlineText(BuildContext context) {
    final l10n = context.l10n;

    return [
      ...switch (options.separation) {
        SeparationModeEnum.none => const <String>[],
        SeparationModeEnum.stems => [l10n.separating_stems_step],
        SeparationModeEnum.instruments => [l10n.isolating_each_one],
      },
      switch (options.engine) {
        TranscriptionEngineEnum.muscriptor =>
          l10n.muscriptor_about_x_s_per_minute(
            options.fast ? 15 : 35,
          ),
        TranscriptionEngineEnum.piano => l10n.piano_model_a_few_seconds,
      },
    ].join(l10n.then);
  }

  @override
  Widget build(BuildContext context) {
    return ServerTaskProgressWidget(
      title: context.l10n.transcribing_x_title(title),
      outline: _outlineText(context),
      status: status,
      cancelling: cancelling,
      onCancel: onCancel,
    );
  }
}

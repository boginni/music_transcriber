import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';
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

  String _outline(BuildContext context) {
    final l10n = context.l10n;
    return [
      ...switch (options.separation) {
        SeparationMode.none => const <String>[],
        SeparationMode.stems => [l10n.step_separating],
        SeparationMode.instruments => [l10n.step_isolating],
      },
      switch (options.engine) {
        TranscriptionEngine.muscriptor => l10n.step_muscriptor(
          options.fast ? 15 : 35,
        ),
        TranscriptionEngine.piano => l10n.step_piano,
      },
    ].join(l10n.steps_then);
  }

  @override
  Widget build(BuildContext context) {
    return ServerTaskProgressWidget(
      title: context.l10n.transcribing_x(title),
      outline: _outline(context),
      status: status,
      cancelling: cancelling,
      onCancel: onCancel,
    );
  }
}

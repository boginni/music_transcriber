import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/label_mode_extensions.dart';
import '../../app/extensions/model_size_extensions.dart';
import '../../app/extensions/separation_mode_extensions.dart';
import '../../app/extensions/transcription_engine_extensions.dart';
import 'project_actions_params.dart';
import 'rename_delete_menu_widget.dart';

class TranscriptionTile extends StatelessWidget {
  const TranscriptionTile({
    super.key,
    required this.job,
    required this.actions,
  });

  final TranscriptionJobEntity job;
  final ProjectActionsParams actions;

  String _settingsText(BuildContext context) {
    final isolator = job.isolator;

    return [
      job.engine.transcriberName(context, job.muscriptor),
      job.separation.shortLabel(context),
      if (isolator != null) isolator.isolatorName(context),
      if (job.fast) context.l10n.fast,
    ].join(', ');
  }

  Future<void> _renameTranscription(BuildContext context) async {
    final name = await NameDialog.show(
      context,
      title: context.l10n.rename,
      initial: job.name,
      label: context.l10n.name,
      hint: context.l10n.empty_described_by_its_settings,
      saveLabel: context.l10n.save,
      cancelLabel: context.l10n.cancel,
    );

    if (name != null) {
      actions.onRenameTranscription(job, name);
    }
  }

  Future<void> _deleteTranscription(BuildContext context) async {
    final isConfirmed = await ConfirmDialog.show(
      context,
      title: context.l10n.delete_this_transcription,
      content:
          context.l10n.its_notes_versions_and_isolated_audio_will_be_removed,
      confirmLabel: context.l10n.delete,
      cancelLabel: context.l10n.cancel,
    );

    if (isConfirmed) {
      actions.onDeleteTranscription(job);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = _settingsText(context);
    final created = DateFormat(
      'd MMM, HH:mm',
      context.locale.toLanguageTag(),
    ).format(job.created);

    return ListTile(
      key: ValueKey('transcription-${job.id}'),
      dense: true,
      leading: const Icon(Icons.library_music_outlined),
      title: Text(job.name.isNotEmpty ? job.name : settings),
      subtitle: Text(
        [
          [
            if (job.name.isNotEmpty) settings,
            job.parts.join(', '),
            if (job.hints.isNotEmpty) l10n.told_x(job.hints.join(', ')),
          ].join(' · '),
          [
            created,
            if (job.analysisId != null) l10n.from_a_detection,

            for (final label in job.labels.entries)
              '${label.key}: ${label.value.label(context)}',
          ].join(' · '),
        ].join('\n'),
      ),
      isThreeLine: true,
      onTap: () => actions.onOpenTranscription(job),
      trailing: RenameDeleteMenuWidget(
        onRename: () => _renameTranscription(context),
        onDelete: () => _deleteTranscription(context),
      ),
    );
  }
}

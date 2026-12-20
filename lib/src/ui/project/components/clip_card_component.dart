import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import 'analysis_tile.dart';
import 'project_actions_params.dart';
import 'transcription_tile.dart';

class ClipCardComponent extends StatelessWidget {
  const ClipCardComponent({
    super.key,
    required this.project,
    required this.clip,
    required this.selected,
    required this.actions,
  });

  final ProjectEntity project;
  final ProjectClipEntity clip;
  final bool selected;
  final ProjectActionsParams actions;

  bool get _whole =>
      clip.start == Duration.zero && clip.end >= project.duration;

  String _rangeText(BuildContext context) => context.l10n.x_y_z(
    clip.start.clipTime,
    clip.end.clipTime,
    clip.length.clipTime,
  );

  Future<void> _renameClip(BuildContext context) async {
    final name = await NameDialog.show(
      context,
      title: context.l10n.rename,
      initial: clip.name,
      label: context.l10n.name,
      saveLabel: context.l10n.save,
      cancelLabel: context.l10n.cancel,
    );

    if (name != null) {
      actions.onRenameClip(clip, name);
    }
  }

  Future<void> _deleteClip(BuildContext context, int analyses, int jobs) async {
    final isConfirmed = await ConfirmDialog.show(
      context,
      title: context.l10n.delete_this_clip,
      content: context.l10n
          .its_x_detections_and_y_transcriptions_will_be_deleted_too(
            analyses,
            jobs,
          ),
      confirmLabel: context.l10n.delete,
      cancelLabel: context.l10n.cancel,
    );

    if (isConfirmed) {
      actions.onDeleteClip(clip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final analyses = project.analysesOf(clip.id);
    final jobs = project.transcriptionsOf(clip.id);
    final unnamedTitle = _whole ? l10n.whole_recording : _rangeText(context);
    final title = clip.name.isNotEmpty ? clip.name : unnamedTitle;

    return Card.outlined(
      margin: const .only(bottom: 12),
      color: selected ? context.colorScheme.secondaryContainer : null,
      child: Padding(
        padding: const .symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            ListTile(
              leading: const Icon(Icons.content_cut),
              title: Text(title, style: context.textTheme.titleSmall),
              subtitle: clip.name.isNotEmpty || _whole
                  ? Text(_rangeText(context))
                  : null,
              onTap: () => actions.onSelectClip(clip),
              trailing: Row(
                mainAxisSize: .min,
                children: [
                  IconButton(
                    tooltip: l10n.select_on_the_waveform,
                    onPressed: () => actions.onSelectClip(clip),
                    icon: const Icon(Icons.highlight_alt),
                  ),
                  IconButton(
                    tooltip: l10n.rename,
                    onPressed: () => _renameClip(context),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: l10n.delete,
                    onPressed: () =>
                        _deleteClip(context, analyses.length, jobs.length),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),

            for (final analysis in analyses)
              Padding(
                padding: const .only(left: 32),
                child: AnalysisTile(analysis: analysis, actions: actions),
              ),

            for (final job in jobs)
              Padding(
                padding: const .only(left: 32),
                child: TranscriptionTile(job: job, actions: actions),
              ),
          ],
        ),
      ),
    );
  }
}

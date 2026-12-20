import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../app/extensions/context_extensions.dart';
import 'clip_card_component.dart';
import 'project_actions_params.dart';
import 'transcription_tile.dart';

class ProjectSuccessComponent extends StatelessWidget {
  const ProjectSuccessComponent({
    super.key,
    required this.project,
    required this.selection,
    required this.waveform,
    required this.actions,
  });

  final ProjectEntity project;
  final ClipEntity selection;
  final Widget waveform;
  final ProjectActionsParams actions;

  Future<void> _renameProject(BuildContext context) async {
    final title = await NameDialog.show(
      context,
      title: context.l10n.rename,
      initial: project.title,
      label: context.l10n.title,
      saveLabel: context.l10n.save,
      cancelLabel: context.l10n.cancel,
      isRequired: true,
    );

    if (title != null) {
      actions.onRename(title);
    }
  }

  Future<void> _deleteProject(BuildContext context) async {
    final isConfirmed = await ConfirmDialog.show(
      context,
      title: context.l10n.delete_this_project,
      content: context.l10n
          .x_its_recording_and_all_its_detections_will_be_removed(
            project.title,
          ),
      confirmLabel: context.l10n.delete,
      cancelLabel: context.l10n.cancel,
    );

    if (isConfirmed) {
      actions.onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final unclipped = project.unclipped;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const .all(24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    project.title,
                    style: context.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.rename,
                  onPressed: () => _renameProject(context),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  key: const ValueKey('delete-project'),
                  tooltip: l10n.delete_project,
                  onPressed: () => _deleteProject(context),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            waveform,
            const SizedBox(height: 32),
            Text(l10n.clips, style: context.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (project.clips.isEmpty) Text(l10n.no_clips_yet),

            for (final clip in project.clips)
              ClipCardComponent(
                key: ValueKey('clip-${clip.id}'),
                project: project,
                clip: clip,
                selected: clip == selection,
                actions: actions,
              ),

            if (unclipped.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                l10n.other_transcriptions,
                style: context.textTheme.titleMedium,
              ),

              for (final job in unclipped)
                TranscriptionTile(job: job, actions: actions),
            ],
          ],
        ),
      ),
    );
  }
}

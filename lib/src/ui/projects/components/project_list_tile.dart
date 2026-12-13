import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';

class ProjectListTile extends StatelessWidget {
  const ProjectListTile({
    super.key,
    required this.project,
    required this.onTap,
    required this.onDelete,
  });

  final ProjectSummaryEntity project;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final created = DateFormat(
      'd MMM, HH:mm',
      context.locale.toLanguageTag(),
    ).format(project.created);

    return ListTile(
      key: ValueKey('project-${project.id}'),
      leading: const Icon(Icons.folder_outlined),
      title: Text(project.title),
      subtitle: Text(
        [
          l10n.x_clips_y_detections_z_transcriptions(
            project.clips,
            project.analyses,
            project.transcriptions,
          ),
          [created, project.duration.clipTime].join(' · '),
        ].join('\n'),
      ),
      isThreeLine: true,
      onTap: onTap,
      trailing: IconButton(
        tooltip: l10n.delete,
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import 'project_list_tile.dart';
import 'projects_welcome_widget.dart';

class ProjectsSuccessComponent extends StatelessWidget {
  const ProjectsSuccessComponent({
    super.key,
    required this.projects,
    required this.onOpen,
    required this.onDelete,
  });

  final List<ProjectSummaryEntity> projects;
  final ValueChanged<ProjectSummaryEntity> onOpen;
  final ValueChanged<ProjectSummaryEntity> onDelete;

  @override
  Widget build(BuildContext context) {
    return ProjectsWelcomeWidget(
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: projects.length,
        itemBuilder: (context, index) {
          final project = projects[index];

          return ProjectListTile(
            project: project,
            onTap: () => onOpen(project),
            onDelete: () => onDelete(project),
          );
        },
      ),
    );
  }
}

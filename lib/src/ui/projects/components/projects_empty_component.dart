import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import 'projects_welcome_widget.dart';

class ProjectsEmptyComponent extends StatelessWidget {
  const ProjectsEmptyComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return ProjectsWelcomeWidget(
      child: Padding(
        padding: const .all(16),
        child: Text(context.l10n.no_projects_yet, textAlign: .center),
      ),
    );
  }
}

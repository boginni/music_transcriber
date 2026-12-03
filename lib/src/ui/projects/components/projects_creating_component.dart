import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../app/extensions/context_extensions.dart';

class ProjectsCreatingComponent extends StatelessWidget {
  const ProjectsCreatingComponent({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          const CircularProgressIndicator(),
          Text(
            context.l10n.opening_x(title),
            style: context.textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}

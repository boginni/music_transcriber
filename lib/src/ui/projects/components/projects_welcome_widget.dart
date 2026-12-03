import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../app/extensions/context_extensions.dart';

class ProjectsWelcomeWidget extends StatelessWidget {
  const ProjectsWelcomeWidget({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          mainAxisSize: .min,
          children: [
            const SizedBox(height: 24),
            Text(context.l10n.pick_a_recording_to_start, textAlign: .center),
            const SizedBox(height: 24),
            Text(
              context.l10n.or_reopen_a_saved_score,
              style: context.textTheme.titleMedium,
            ),
            Flexible(child: child),
          ],
        ),
      ),
    );
  }
}

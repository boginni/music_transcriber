import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../app/extensions/context_extensions.dart';

/// Nothing open yet: how to start, and the saved scores ([library]).
class TranscribeWelcomeComponent extends StatelessWidget {
  const TranscribeWelcomeComponent({super.key, required this.library});

  final Widget library;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          mainAxisSize: .min,
          children: [
            const SizedBox(height: 24),
            Text(context.l10n.welcome_text, textAlign: .center),
            const SizedBox(height: 24),
            Text(
              context.l10n.reopen_saved,
              style: context.textTheme.titleMedium,
            ),
            Flexible(child: library),
          ],
        ),
      ),
    );
  }
}

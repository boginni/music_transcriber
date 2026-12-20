import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../app/extensions/context_extensions.dart';

class TranscriptionSetupFailureComponent extends StatelessWidget {
  const TranscriptionSetupFailureComponent({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final onRetry = this.onRetry;

    return Center(
      child: Padding(
        padding: const .all(24),
        child: Column(
          mainAxisSize: .min,
          spacing: 8,
          children: [
            SelectableText(
              message,
              textAlign: .center,
              style: TextStyle(color: context.colorScheme.error),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: Text(context.l10n.retry)),
          ],
        ),
      ),
    );
  }
}

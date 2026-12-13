import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

class StartServerButton extends StatelessWidget {
  const StartServerButton({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      key: const ValueKey('server-start'),
      onPressed: onStart,
      icon: const Icon(Icons.play_arrow),
      label: Text(context.l10n.start_server),
    );
  }
}

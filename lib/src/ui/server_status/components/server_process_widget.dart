import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../controllers/server_process_store.dart';

class ServerProcessWidget extends StatelessWidget {
  const ServerProcessWidget({
    super.key,
    required this.process,
    required this.online,
    required this.onStart,
    required this.onStop,
    required this.onRestart,
  });

  final ServerProcessStoreState process;
  final bool online;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (process) {
      ServerProcessStoreInitialState() => const SizedBox.shrink(),
      ServerProcessStoreStoppedState() when online => Tooltip(
        message: l10n.the_server_was_started_outside_the_app,
        child: const Icon(Icons.dns_outlined, key: ValueKey('server-outside')),
      ),
      ServerProcessStoreStoppedState() => _start(context),
      ServerProcessStoreStartingState() => _working(l10n.starting_server),
      ServerProcessStoreStoppingState() => _working(l10n.stopping_server),
      ServerProcessStoreRunningState() => Row(
        mainAxisSize: .min,
        children: [
          IconButton(
            key: const ValueKey('server-restart'),
            tooltip: l10n.restart_server,
            onPressed: onRestart,
            icon: const Icon(Icons.restart_alt),
          ),
          IconButton(
            key: const ValueKey('server-stop'),
            tooltip: l10n.stop_server,
            onPressed: onStop,
            icon: const Icon(Icons.stop_circle_outlined),
          ),
        ],
      ),
      ServerProcessStoreExitedState(:final code, :final log) => Row(
        mainAxisSize: .min,
        children: [
          TextButton.icon(
            key: const ValueKey('server-log'),
            onPressed: () => _showLog(context, log),
            icon: Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
            ),
            label: Text(l10n.server_stopped_code_x(code)),
          ),
          _start(context),
        ],
      ),
    };
  }

  Widget _start(BuildContext context) => TextButton.icon(
    key: const ValueKey('server-start'),
    onPressed: onStart,
    icon: const Icon(Icons.play_arrow),
    label: Text(context.l10n.start_server),
  );

  Widget _working(String label) => Row(
    mainAxisSize: .min,
    spacing: 8,
    children: [
      const SizedBox.square(
        dimension: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      Text(label),
    ],
  );

  Future<void> _showLog(BuildContext context, List<String> log) =>
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.server_log),
          content: SizedBox(
            width: 720,
            child: SingleChildScrollView(
              child: SelectableText(
                log.join('\n'),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.l10n.close),
            ),
          ],
        ),
      );
}

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../controllers/player_store.dart';

/// Back a few seconds, play/pause, stop, forward a few seconds. The page
/// binds the same to the keyboard (space, ←, →).
class TransportComponent extends StatelessWidget {
  const TransportComponent({
    super.key,
    required this.store,
    required this.onTogglePlay,
    required this.onStop,
    required this.onSkip,
  });

  /// How far the skip buttons (and arrow keys) jump.
  static const skip = Duration(seconds: 5);

  final PlayerStore store;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final ValueChanged<Duration> onSkip;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final enabled = store.length > Duration.zero;
    return Row(
      mainAxisSize: .min,
      children: [
        IconButton(
          tooltip: l10n.skip_back(skip.inSeconds),
          onPressed: enabled ? () => onSkip(-skip) : null,
          icon: const Icon(Icons.replay_5),
        ),
        IconButton.filled(
          iconSize: 32,
          tooltip: l10n.play_pause_key(store.playing ? l10n.pause : l10n.play),
          onPressed: enabled ? onTogglePlay : null,
          icon: Icon(store.playing ? Icons.pause : Icons.play_arrow),
        ),
        IconButton(
          tooltip: l10n.stop,
          onPressed: enabled ? onStop : null,
          icon: const Icon(Icons.stop),
        ),
        IconButton(
          tooltip: l10n.skip_forward(skip.inSeconds),
          onPressed: enabled ? () => onSkip(skip) : null,
          icon: const Icon(Icons.forward_5),
        ),
      ],
    );
  }
}

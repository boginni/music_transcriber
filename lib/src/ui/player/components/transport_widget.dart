import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

class TransportWidget extends StatelessWidget {
  const TransportWidget({
    super.key,
    required this.playing,
    required this.enabled,
    required this.skipBy,
    required this.onTogglePlay,
    required this.onStop,
    required this.onSkip,
  });

  final bool playing;
  final bool enabled;
  final Duration skipBy;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final ValueChanged<Duration> onSkip;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: .min,
      children: [
        IconButton(
          tooltip: l10n.back_x_s(skipBy.inSeconds),
          onPressed: enabled ? () => onSkip(-skipBy) : null,
          icon: const Icon(Icons.replay_5),
        ),
        IconButton.filled(
          iconSize: 32,
          tooltip: l10n.x_space(playing ? l10n.pause : l10n.play),
          onPressed: enabled ? onTogglePlay : null,
          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
        ),
        IconButton(
          tooltip: l10n.stop,
          onPressed: enabled ? onStop : null,
          icon: const Icon(Icons.stop),
        ),
        IconButton(
          tooltip: l10n.forward_x_s(skipBy.inSeconds),
          onPressed: enabled ? () => onSkip(skipBy) : null,
          icon: const Icon(Icons.forward_5),
        ),
      ],
    );
  }
}

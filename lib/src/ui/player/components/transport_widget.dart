import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

// What a back or forward button does: seconds on a recording, bars on a sheet.
typedef TransportJump = ({
  String tooltip,
  IconData icon,
  VoidCallback onPressed,
});

class TransportWidget extends StatelessWidget {
  const TransportWidget({
    super.key,
    required this.playing,
    required this.enabled,
    required this.back,
    required this.forward,
    required this.onTogglePlay,
    required this.onStop,
  });

  // Seconds back and forward, for recordings without a beat grid.
  static (TransportJump, TransportJump) bySeconds(
    BuildContext context,
    Duration by,
    ValueChanged<Duration> onSkip,
  ) {
    final l10n = context.l10n;
    return (
      (
        tooltip: l10n.back_x_s(by.inSeconds),
        icon: Icons.replay_5,
        onPressed: () => onSkip(-by),
      ),
      (
        tooltip: l10n.forward_x_s(by.inSeconds),
        icon: Icons.forward_5,
        onPressed: () => onSkip(by),
      ),
    );
  }

  final bool playing;
  final bool enabled;
  final TransportJump back;
  final TransportJump forward;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: .min,
      children: [
        IconButton(
          key: const ValueKey('transport-back'),
          tooltip: back.tooltip,
          onPressed: enabled ? back.onPressed : null,
          icon: Icon(back.icon),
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
          key: const ValueKey('transport-forward'),
          tooltip: forward.tooltip,
          onPressed: enabled ? forward.onPressed : null,
          icon: Icon(forward.icon),
        ),
      ],
    );
  }
}

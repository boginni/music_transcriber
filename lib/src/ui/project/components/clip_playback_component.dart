import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:media_playback_components/media_playback_components.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/transport_extensions.dart';
import '../../player/controllers/player_store.dart';

class ClipPlaybackComponent extends StatelessWidget {
  const ClipPlaybackComponent({
    super.key,
    required this.player,
    required this.skipBy,
    required this.onTogglePlay,
    required this.onStop,
    required this.onSkip,
    required this.onPlayClip,
  });

  final PlayerStoreState player;
  final Duration skipBy;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final ValueChanged<Duration> onSkip;
  final VoidCallback onPlayClip;

  @override
  Widget build(BuildContext context) {
    final jumps = context.jumpsBySeconds(skipBy, onSkip);

    return Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: .center,
      children: [
        TransportWidget(
          playing: player.playing,
          enabled: !player.isEmpty,
          back: jumps.back,
          forward: jumps.forward,
          texts: context.transportTexts,
          onTogglePlay: onTogglePlay,
          onStop: onStop,
        ),
        Text(player.position.clipTime),
        FilledButton.tonalIcon(
          onPressed: player.isEmpty ? null : onPlayClip,
          icon: const Icon(Icons.play_circle_outline),
          label: Text(context.l10n.play_the_part),
        ),
        if (player.loading)
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
      ],
    );
  }
}

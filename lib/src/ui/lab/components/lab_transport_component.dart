import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:media_playback_components/media_playback_components.dart';

import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/transport_extensions.dart';
import '../../player/controllers/player_store.dart';

class LabTransportComponent extends StatelessWidget {
  const LabTransportComponent({
    super.key,
    required this.player,
    required this.skipBy,
    required this.onTogglePlay,
    required this.onStop,
    required this.onSkip,
    required this.onSeek,
  });

  final PlayerStoreState player;
  final Duration skipBy;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final ValueChanged<Duration> onSkip;
  final ValueChanged<Duration> onSeek;

  @override
  Widget build(BuildContext context) {
    final jumps = context.jumpsBySeconds(skipBy, onSkip);
    final length = player.length;

    return Padding(
      padding: const .symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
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
              const SizedBox(width: 12),
              Text('${player.position.clipTime} / ${length.clipTime}'),
              Expanded(
                child: Slider(
                  value: player.position.inMilliseconds
                      .clamp(0, length.inMilliseconds)
                      .toDouble(),
                  max: length.inMilliseconds.toDouble().clamp(
                    1,
                    double.infinity,
                  ),
                  onChanged: player.isEmpty
                      ? null
                      : (v) => onSeek(Duration(milliseconds: v.round())),
                ),
              ),
              if (player.loading)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          Text(
            context.l10n.space_play_pause_previous_next_rate,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

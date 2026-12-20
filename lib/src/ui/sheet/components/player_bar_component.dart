import 'package:sheet_music/sheet_music.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:media_playback_components/media_playback_components.dart';

import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/transport_extensions.dart';
import '../../player/controllers/player_store.dart';
import 'tempo_widget.dart';

class PlayerBarComponent extends StatelessWidget {
  const PlayerBarComponent({
    super.key,
    required this.player,
    required this.timing,
    required this.onTogglePlay,
    required this.onStop,
    required this.onBarBack,
    required this.onBarForward,
    required this.onSeek,
    required this.onSlower,
    required this.onFaster,
    required this.onTypeTempo,
    required this.onResetTempo,
  });

  final PlayerStoreState player;
  final TimingEntity timing;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final VoidCallback onBarBack;
  final VoidCallback onBarForward;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onSlower;
  final VoidCallback onFaster;
  final VoidCallback onTypeTempo;
  final VoidCallback onResetTempo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final length = player.length;
    final position = player.position;
    final failure = player.failure;
    final hasSilentRecordings =
        player.speed != 1 &&
        player.tracks.any((track) => track.silencedAt(player.speed));

    return Padding(
      padding: const .fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            children: [
              TransportWidget(
                playing: player.playing,
                enabled: !player.isEmpty,
                back: TransportJumpEntity(
                  tooltip: l10n.back_one_bar,
                  icon: Icons.skip_previous,
                  onPressed: onBarBack,
                ),
                forward: TransportJumpEntity(
                  tooltip: l10n.forward_one_bar,
                  icon: Icons.skip_next,
                  onPressed: onBarForward,
                ),
                texts: context.transportTexts,
                onTogglePlay: onTogglePlay,
                onStop: onStop,
              ),
              const SizedBox(width: 12),
              Text('${position.clockTime} / ${length.clockTime}'),
              Expanded(
                child: Slider(
                  value: position.inMilliseconds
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
              TempoWidget(
                bpm: timing.bpmAt(player.speed),
                originalBpm: timing.bpmAt(1),
                enabled: !player.isEmpty,
                onSlower: onSlower,
                onFaster: onFaster,
                onType: onTypeTempo,
                onReset: onResetTempo,
              ),
              SizedBox(
                width: 110,
                child: Text(
                  l10n.bar_x(timing.barAt(player.audibleSeconds)),
                  style: context.textTheme.titleMedium,
                ),
              ),
              if (player.loading)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (hasSilentRecordings)
            Text(
              l10n.recordings_are_silent_at_x_bpm(timing.bpmAt(player.speed)),
              style: context.textTheme.bodySmall,
            ),
          Text(
            l10n.space_play_pause_back_forward_zoom,
            key: const ValueKey('keyboard-hints'),
            style: context.textTheme.bodySmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
          if (failure != null)
            Text(
              l10n.playback_problem_x(failure.toString()),
              style: TextStyle(color: context.colorScheme.error),
            ),
        ],
      ),
    );
  }
}

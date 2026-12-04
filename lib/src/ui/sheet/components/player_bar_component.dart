import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/timing_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../player/components/transport_widget.dart';
import '../../player/controllers/player_store.dart';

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
    required this.onSpeed,
  });

  static const speeds = [
    0.25,
    0.5,
    0.6,
    0.7,
    0.75,
    0.8,
    0.9,
    1.0,
    1.1,
    1.25,
    1.5,
  ];

  final PlayerStoreState player;
  final TimingEntity timing;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final VoidCallback onBarBack;
  final VoidCallback onBarForward;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<double> onSpeed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final length = player.length;
    final position = player.position;
    final failure = player.failure;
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
                back: (
                  tooltip: l10n.back_one_bar,
                  icon: Icons.skip_previous,
                  onPressed: onBarBack,
                ),
                forward: (
                  tooltip: l10n.forward_one_bar,
                  icon: Icons.skip_next,
                  onPressed: onBarForward,
                ),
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
              _speedMenu(context),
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
          if (player.speed != 1 &&
              player.tracks.any((t) => t.silencedAt(player.speed)))
            Text(
              l10n.recordings_are_silent_at_x_percent(
                (player.speed * 100).round(),
              ),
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

  Widget _speedMenu(BuildContext context) {
    final l10n = context.l10n;
    final speed = player.speed;
    String label(double s) =>
        l10n.x_percent_y_bpm((s * 100).round(), (timing.bpm * s).round());
    return PopupMenuButton<double>(
      tooltip: l10n.playback_speed,
      initialValue: speed,
      onSelected: onSpeed,
      itemBuilder: (context) => [
        for (final s in speeds) PopupMenuItem(value: s, child: Text(label(s))),
      ],
      child: Padding(
        padding: const .symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: .min,
          spacing: 4,
          children: [
            Icon(
              Icons.speed,
              size: 20,
              color: speed == 1 ? null : context.colorScheme.primary,
            ),
            Text(
              label(speed),
              style: speed == 1
                  ? null
                  : TextStyle(color: context.colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }
}

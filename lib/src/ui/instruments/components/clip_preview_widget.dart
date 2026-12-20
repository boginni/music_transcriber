import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:media_playback_components/media_playback_components.dart';

import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../player/controllers/player_store.dart';

class ClipPreviewWidget extends StatelessWidget {
  const ClipPreviewWidget({
    super.key,
    required this.recording,
    required this.clip,
    required this.player,
    required this.onPlay,
    required this.onPause,
    required this.onSeek,
  });

  final RecordingEntity recording;
  final ClipEntity clip;
  final PlayerStoreState player;
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final ValueChanged<Duration> onSeek;

  List<double> get _peaks {
    final peaks = recording.peaks;
    final total = recording.duration.inMicroseconds;

    if (peaks.isEmpty || total == 0) {
      return peaks;
    }

    int at(Duration time) => (time.inMicroseconds / total * peaks.length)
        .round()
        .clamp(0, peaks.length);
    final startIndex = at(clip.start);

    return peaks.sublist(
      startIndex,
      at(clip.end).clamp(startIndex + 1, peaks.length),
    );
  }

  double get _position {
    final length = clip.length.inMicroseconds;

    if (length == 0) {
      return 0;
    }

    return (player.position - clip.start).inMicroseconds / length;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final playOrPause = player.playing ? onPause : onPlay;

    return Row(
      spacing: 8,
      children: [
        IconButton.filledTonal(
          tooltip: player.playing ? context.l10n.pause : context.l10n.play,
          onPressed: player.isEmpty ? null : playOrPause,
          icon: Icon(player.playing ? Icons.pause : Icons.play_arrow),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                key: const ValueKey('clip-preview'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => onSeek(
                  clip.start +
                      clip.length *
                          (d.localPosition.dx / constraints.maxWidth).clamp(
                            0.0,
                            1.0,
                          ),
                ),
                child: SizedBox(
                  height: 64,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: WaveformPainter(
                      peaks: _peaks,
                      start: 0,
                      end: 1,
                      position: _position,
                      selected: colors.primary,
                      unselected: colors.outlineVariant,
                      highlight: colors.primaryContainer.withValues(alpha: 0.3),
                      playhead: colors.tertiary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Text(
          '${clip.start.clipTime} – ${clip.end.clipTime}',
          style: context.textTheme.bodySmall,
        ),
      ],
    );
  }
}

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../controllers/player_store.dart';
import 'recording_clip_component.dart';

/// The chosen part's waveform, playable: what the engine will hear when it
/// transcribes the raw recording. A click on the waveform seeks there.
class ClipPreviewComponent extends StatelessWidget {
  const ClipPreviewComponent({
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
  final PlayerStore player;

  /// Plays the part (to its end).
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final ValueChanged<Duration> onSeek;

  /// The recording's peaks within the part.
  List<double> get _peaks {
    final peaks = recording.peaks;
    final total = recording.duration.inMicroseconds;
    if (peaks.isEmpty || total == 0) {
      return peaks;
    }
    int at(Duration d) => (d.inMicroseconds / total * peaks.length)
        .round()
        .clamp(0, peaks.length);
    final from = at(clip.start);
    return peaks.sublist(from, at(clip.end).clamp(from + 1, peaks.length));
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
    final colors = Theme.of(context).colorScheme;
    final peaks = _peaks;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => Row(
        spacing: 8,
        children: [
          IconButton.filledTonal(
            tooltip: player.playing ? context.l10n.pause : context.l10n.play,
            onPressed: player.length > Duration.zero
                ? (player.playing ? onPause : onPlay)
                : null,
            icon: Icon(player.playing ? Icons.pause : Icons.play_arrow),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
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
                      peaks: peaks,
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
              ),
            ),
          ),
          Text(
            '${formatClipTime(clip.start)} – ${formatClipTime(clip.end)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

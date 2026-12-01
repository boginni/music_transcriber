import 'dart:math' as math;

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../controllers/player_store.dart';
import 'transport_component.dart';

/// An opened recording's waveform: the user selects the part to transcribe
/// (dragging over it or the slider's ends) and listens to it first.
class RecordingClipComponent extends StatefulWidget {
  const RecordingClipComponent({
    super.key,
    required this.recording,
    required this.initial,
    required this.player,
    required this.onTogglePlay,
    required this.onStop,
    required this.onSkip,
    required this.onSeek,
    required this.onPlayClip,
    required this.onAnalyze,
    required this.onTranscribeRaw,
    required this.onCancel,
  });

  final RecordingEntity recording;
  final ClipEntity initial;
  final PlayerStore player;

  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final ValueChanged<Duration> onSkip;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<ClipEntity> onPlayClip;
  final ValueChanged<ClipEntity> onAnalyze;

  /// Transcribes the part straight away, the engine hearing the raw mix (no
  /// analysis: the user already knows the song works that way).
  final ValueChanged<ClipEntity> onTranscribeRaw;
  final VoidCallback onCancel;

  /// Shorter parts are refused by the server.
  static const minLength = Duration(seconds: 2);

  @override
  State<RecordingClipComponent> createState() => _RecordingClipComponentState();
}

class _RecordingClipComponentState extends State<RecordingClipComponent> {
  late ClipEntity _clip = widget.initial;
  double? _dragFrom; // seconds

  RecordingEntity get recording => widget.recording;

  double get _total => recording.duration.inMicroseconds / 1e6;

  static Duration _at(double seconds) =>
      Duration(microseconds: (seconds * 1e6).round());

  static double _s(Duration d) => d.inMicroseconds / 1e6;

  void _set(double a, double b) {
    var start = math.max(0.0, math.min(a, b));
    var end = math.min(_total, math.max(a, b));
    final min = _s(RecordingClipComponent.minLength);
    if (end - start < min) {
      end = math.min(_total, start + min);
      start = math.max(0, end - min);
    }
    setState(() => _clip = ClipEntity(start: _at(start), end: _at(end)));
  }

  double _secondsAt(double x, double width) =>
      (x / width).clamp(0.0, 1.0) * _total;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colorScheme;
    final position = widget.player.position;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const .all(24),
          children: [
            Text(
              l10n.choose_part_title(recording.title),
              style: context.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(l10n.choose_part_text),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  key: const ValueKey('waveform'),
                  behavior: HitTestBehavior.opaque,
                  // The selection starts where the drag starts, not past
                  // the touch slop.
                  dragStartBehavior: DragStartBehavior.down,
                  onTapUp: (d) =>
                      widget.onSeek(_at(_secondsAt(d.localPosition.dx, width))),
                  onHorizontalDragStart: (d) =>
                      _dragFrom = _secondsAt(d.localPosition.dx, width),
                  onHorizontalDragUpdate: (d) => _set(
                    _dragFrom ?? 0,
                    _secondsAt(d.localPosition.dx, width),
                  ),
                  onHorizontalDragEnd: (_) => _dragFrom = null,
                  child: SizedBox(
                    height: 140,
                    child: CustomPaint(
                      painter: WaveformPainter(
                        peaks: recording.peaks,
                        start: _s(_clip.start) / _total,
                        end: _s(_clip.end) / _total,
                        position: _s(position) / _total,
                        selected: colors.primary,
                        unselected: colors.onSurfaceVariant.withValues(
                          alpha: 0.35,
                        ),
                        highlight: colors.primaryContainer.withValues(
                          alpha: 0.35,
                        ),
                        playhead: colors.tertiary,
                      ),
                    ),
                  ),
                );
              },
            ),
            RangeSlider(
              values: RangeValues(_s(_clip.start), _s(_clip.end)),
              max: _total,
              onChanged: (v) => _set(v.start, v.end),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: .center,
              children: [
                Text(
                  l10n.clip_range(
                    formatClipTime(_clip.start),
                    formatClipTime(_clip.end),
                    formatClipTime(_clip.length),
                  ),
                  style: context.textTheme.titleMedium,
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _set(_s(position), _s(_clip.end)),
                  child: Text(l10n.clip_start_here),
                ),
                OutlinedButton(
                  onPressed: () => _set(_s(_clip.start), _s(position)),
                  child: Text(l10n.clip_end_here),
                ),
                TextButton(
                  onPressed: () => _set(0, _total),
                  child: Text(l10n.clip_whole),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: .center,
              children: [
                TransportComponent(
                  store: widget.player,
                  onTogglePlay: widget.onTogglePlay,
                  onStop: widget.onStop,
                  onSkip: widget.onSkip,
                ),
                Text(formatClipTime(position)),
                FilledButton.tonalIcon(
                  onPressed: widget.player.length > Duration.zero
                      ? () => widget.onPlayClip(_clip)
                      : null,
                  icon: const Icon(Icons.play_circle_outline),
                  label: Text(l10n.play_part),
                ),
                if (widget.player.loading)
                  const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: .end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: widget.onCancel,
                  child: Text(l10n.cancel),
                ),
                Tooltip(
                  message: l10n.transcribe_raw_tooltip,
                  child: OutlinedButton.icon(
                    onPressed: () => widget.onTranscribeRaw(_clip),
                    icon: const Icon(Icons.graphic_eq),
                    label: Text(l10n.transcribe_raw),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => widget.onAnalyze(_clip),
                  icon: const Icon(Icons.search),
                  label: Text(l10n.analyze_part),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 1:05.3
String formatClipTime(Duration d) {
  final tenths = (d.inMilliseconds / 100).round();
  final minutes = tenths ~/ 600;
  final seconds = (tenths % 600) / 10;
  return '$minutes:${seconds.toStringAsFixed(1).padLeft(4, '0')}';
}

/// A recording's waveform ([peaks], 0..1), the part from [start] to [end]
/// highlighted and a playhead at [position] (fractions of the recording).
class WaveformPainter extends CustomPainter {
  WaveformPainter({
    required this.peaks,
    required this.start,
    required this.end,
    required this.position,
    required this.selected,
    required this.unselected,
    required this.highlight,
    required this.playhead,
  });

  final List<double> peaks;

  /// Fractions of the recording, 0..1.
  final double start;
  final double end;
  final double position;
  final Color selected;
  final Color unselected;
  final Color highlight;
  final Color playhead;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTRB(start * size.width, 0, end * size.width, size.height),
      Paint()..color = highlight,
    );
    if (peaks.isNotEmpty) {
      final mid = size.height / 2;
      final step = size.width / peaks.length;
      final on = Paint()
        ..color = selected
        ..strokeWidth = math.max(1, step * 0.7);
      final off = Paint()
        ..color = unselected
        ..strokeWidth = on.strokeWidth;
      for (final (i, p) in peaks.indexed) {
        final x = (i + 0.5) * step;
        final f = x / size.width;
        final h = math.max(1, p * mid * 0.95);
        canvas.drawLine(
          Offset(x, mid - h),
          Offset(x, mid + h),
          f >= start && f <= end ? on : off,
        );
      }
    }
    final x = position.clamp(0.0, 1.0) * size.width;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = playhead
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(WaveformPainter old) =>
      old.peaks != peaks ||
      old.start != start ||
      old.end != end ||
      old.position != position ||
      old.selected != selected;
}

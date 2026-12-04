import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../player/components/transport_widget.dart';
import '../../player/components/waveform_painter.dart';
import '../../player/controllers/player_store.dart';

class RecordingClipComponent extends StatefulWidget {
  const RecordingClipComponent({
    super.key,
    required this.recording,
    required this.selection,
    required this.player,
    required this.skipBy,
    required this.onSelect,
    required this.onTogglePlay,
    required this.onStop,
    required this.onSkip,
    required this.onSeek,
    required this.onPlayClip,
    required this.onAnalyze,
    required this.onTranscribeRaw,
    required this.onTranscribeStems,
    required this.onChooseInstruments,
  });

  final RecordingEntity recording;
  final ClipEntity selection;
  final PlayerStoreState player;
  final Duration skipBy;
  final void Function(Duration a, Duration b) onSelect;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final ValueChanged<Duration> onSkip;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onPlayClip;
  final VoidCallback onAnalyze;
  final VoidCallback onTranscribeRaw;
  final VoidCallback onTranscribeStems;
  final VoidCallback onChooseInstruments;

  @override
  State<RecordingClipComponent> createState() => _RecordingClipComponentState();
}

class _RecordingClipComponentState extends State<RecordingClipComponent> {
  Duration? _dragFrom;

  Duration get _total => widget.recording.duration;

  double _fraction(Duration d) =>
      _total == Duration.zero ? 0 : d.inMicroseconds / _total.inMicroseconds;

  Duration _at(double fraction) => _total * fraction.clamp(0.0, 1.0);

  Duration _atX(double x, double width) => _at(x / width);

  @override
  Widget build(BuildContext context) {
    final jumps = TransportWidget.bySeconds(
      context,
      widget.skipBy,
      widget.onSkip,
    );
    final l10n = context.l10n;
    final colors = context.colorScheme;
    final selection = widget.selection;
    final position = widget.player.position;
    final total = _total.inMicroseconds / 1e6;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Text(l10n.drag_over_the_waveform_to_select_a_part),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              key: const ValueKey('waveform'),
              behavior: HitTestBehavior.opaque,
              // The selection starts where the drag starts, not past the
              // touch slop.
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: (d) => widget.onSeek(_atX(d.localPosition.dx, width)),
              onHorizontalDragStart: (d) =>
                  _dragFrom = _atX(d.localPosition.dx, width),
              onHorizontalDragUpdate: (d) => widget.onSelect(
                _dragFrom ?? Duration.zero,
                _atX(d.localPosition.dx, width),
              ),
              onHorizontalDragEnd: (_) => _dragFrom = null,
              child: SizedBox(
                height: 140,
                child: CustomPaint(
                  painter: WaveformPainter(
                    peaks: widget.recording.peaks,
                    start: _fraction(selection.start),
                    end: _fraction(selection.end),
                    position: _fraction(position),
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
          values: RangeValues(
            selection.start.inMicroseconds / 1e6,
            selection.end.inMicroseconds / 1e6,
          ),
          max: total,
          onChanged: (v) => widget.onSelect(
            _at(v.start / total),
            _at(v.end / total),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: .center,
          children: [
            Text(
              l10n.x_y_z(
                selection.start.clipTime,
                selection.end.clipTime,
                selection.length.clipTime,
              ),
              style: context.textTheme.titleMedium,
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () => widget.onSelect(position, selection.end),
              child: Text(l10n.start_here),
            ),
            OutlinedButton(
              onPressed: () => widget.onSelect(selection.start, position),
              child: Text(l10n.end_here),
            ),
            TextButton(
              onPressed: () => widget.onSelect(Duration.zero, _total),
              child: Text(l10n.whole_recording),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: .center,
          children: [
            TransportWidget(
              playing: widget.player.playing,
              enabled: !widget.player.isEmpty,
              back: jumps.$1,
              forward: jumps.$2,
              onTogglePlay: widget.onTogglePlay,
              onStop: widget.onStop,
            ),
            Text(position.clipTime),
            FilledButton.tonalIcon(
              onPressed: widget.player.isEmpty ? null : widget.onPlayClip,
              icon: const Icon(Icons.play_circle_outline),
              label: Text(l10n.play_the_part),
            ),
            if (widget.player.loading)
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            Tooltip(
              message: l10n.skip_detection_the_engine_hears_the_whole_mix,
              child: OutlinedButton.icon(
                key: const ValueKey('transcribe-raw'),
                onPressed: widget.onTranscribeRaw,
                icon: const Icon(Icons.graphic_eq),
                label: Text(l10n.transcribe_raw),
              ),
            ),
            Tooltip(
              message:
                  l10n.skip_detection_demucs_splits_the_mix_into_fixed_stems,
              child: OutlinedButton.icon(
                key: const ValueKey('transcribe-stems'),
                onPressed: widget.onTranscribeStems,
                icon: const Icon(Icons.call_split),
                label: Text(l10n.transcribe_demucs_stems),
              ),
            ),
            Tooltip(
              message: l10n.skip_detection_tick_the_instruments_yourself,
              child: OutlinedButton.icon(
                key: const ValueKey('choose-instruments'),
                onPressed: widget.onChooseInstruments,
                icon: const Icon(Icons.checklist),
                label: Text(l10n.choose_instruments),
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('analyze'),
              onPressed: widget.onAnalyze,
              icon: const Icon(Icons.search),
              label: Text(l10n.detect_instruments),
            ),
          ],
        ),
      ],
    );
  }
}

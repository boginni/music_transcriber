import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:media_playback_components/media_playback_components.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../app/extensions/context_extensions.dart';

/// A waveform of the [RecordingEntity], where a drag selects a part.
///
/// The drag starts where it is pressed, not past the touch slop, hence
/// [DragStartBehavior.down].
class WaveformSelectorComponent extends StatefulWidget {
  const WaveformSelectorComponent({
    super.key,
    required this.recording,
    required this.selection,
    required this.position,
    required this.onSelect,
    required this.onSeek,
  });

  final RecordingEntity recording;
  final ClipEntity selection;
  final Duration position;
  final void Function(Duration start, Duration end) onSelect;
  final ValueChanged<Duration> onSeek;

  @override
  State<WaveformSelectorComponent> createState() =>
      _WaveformSelectorComponentState();
}

class _WaveformSelectorComponentState extends State<WaveformSelectorComponent> {
  final dragStart = ValueNotifier<Duration?>(null);

  @override
  void dispose() {
    dragStart.dispose();
    super.dispose();
  }

  Duration get _total => widget.recording.duration;

  double _fractionOf(Duration time) =>
      _total == Duration.zero ? 0 : time.inMicroseconds / _total.inMicroseconds;

  Duration _timeAt(double fraction) => _total * fraction.clamp(0.0, 1.0);

  Duration _atX(double x, double width) => _timeAt(x / width);

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final selection = widget.selection;
    final total = _total.inMicroseconds / 1e6;

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;

            return GestureDetector(
              key: const ValueKey('waveform'),
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: (d) => widget.onSeek(_atX(d.localPosition.dx, width)),
              onHorizontalDragStart: (d) =>
                  dragStart.value = _atX(d.localPosition.dx, width),
              onHorizontalDragUpdate: (d) => widget.onSelect(
                dragStart.value ?? Duration.zero,
                _atX(d.localPosition.dx, width),
              ),
              onHorizontalDragEnd: (_) => dragStart.value = null,
              child: SizedBox(
                height: 140,
                child: CustomPaint(
                  painter: WaveformPainter(
                    peaks: widget.recording.peaks,
                    start: _fractionOf(selection.start),
                    end: _fractionOf(selection.end),
                    position: _fractionOf(widget.position),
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
            _timeAt(v.start / total),
            _timeAt(v.end / total),
          ),
        ),
      ],
    );
  }
}

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/synth_instrument_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../player/controllers/mix_track.dart';

class TrackStripWidget extends StatelessWidget {
  const TrackStripWidget({
    super.key,
    required this.track,
    required this.instruments,
    required this.onSource,
    required this.onVolume,
    required this.onInstrument,
    this.color,
    this.notes,
    this.shown,
    this.onShow,
    this.onTranscribe,
  });

  final MixTrack track;
  final List<SynthInstrumentEntity> instruments;
  final ValueChanged<TrackSource> onSource;
  final ValueChanged<double> onVolume;
  final ValueChanged<int> onInstrument;
  final Color? color;
  final int? notes;
  final bool? shown;
  final ValueChanged<bool>? onShow;
  final VoidCallback? onTranscribe;

  static bool isEnabled(MixTrack track, bool? shown) =>
      track.source != TrackSource.off && shown != false;

  String _name(BuildContext context) => switch (track.id) {
    MixTrack.mixId when !track.hasSynth => context.l10n.full_recording,
    MixTrack.drumsId when !track.hasSynth => context.l10n.drums,
    _ => track.name,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasSynth = track.hasSynth;
    final offered = [
      for (final i in instruments)
        if (i.percussion == track.percussion) i,
    ];
    final known = offered.any((i) => i.program == track.program);
    final on = isEnabled(track, shown);
    final scheme = context.colorScheme;
    final tint = color ?? scheme.primary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: on
            ? Color.alphaBlend(
                tint.withValues(alpha: 0.10),
                scheme.surfaceContainerHigh,
              )
            : scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: on ? tint.withValues(alpha: 0.7) : scheme.outlineVariant,
          width: on ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: on ? tint.withValues(alpha: 0.30) : Colors.transparent,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const .all(8),
        child: SizedBox(
          width: 290,
          child: Column(
            crossAxisAlignment: .start,
            spacing: 4,
            children: [
              Row(
                spacing: 6,
                children: [
                  if (color case final color?)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      _name(context),
                      style: context.textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (notes case final n?)
                    Text(
                      l10n.x_notes(n),
                      style: context.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (shown case final shown?)
                    IconButton(
                      key: ValueKey('eye-${track.id}'),
                      visualDensity: VisualDensity.compact,
                      tooltip: shown
                          ? l10n.hide_on_the_sheet
                          : l10n.show_on_the_sheet,
                      onPressed: () => onShow?.call(!shown),
                      icon: Icon(
                        shown
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                ],
              ),
              SegmentedButton<TrackSource>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(
                    value: TrackSource.off,
                    label: Text(l10n.off),
                  ),
                  if (hasSynth)
                    ButtonSegment(
                      value: TrackSource.synth,
                      label: Text(l10n.synth),
                      tooltip: l10n.play_the_transcribed_notes,
                    ),
                  if (track.originalUrl != null)
                    ButtonSegment(
                      value: TrackSource.original,
                      label: Text(l10n.original),
                      tooltip: l10n.play_the_real_recording,
                    ),
                ],
                selected: {track.source},
                onSelectionChanged: (s) => onSource(s.first),
              ),
              if (onTranscribe case final transcribe? when !hasSynth)
                Tooltip(
                  message: l10n.transcribe_the_separated_drums_into_notes,
                  child: TextButton.icon(
                    key: ValueKey('transcribe-${track.id}'),
                    onPressed: transcribe,
                    icon: const Icon(Icons.music_note_outlined),
                    label: Text(l10n.write_the_drums),
                  ),
                ),
              if (hasSynth)
                DropdownButton<int>(
                  isExpanded: true,
                  isDense: true,
                  value: known ? track.program : null,
                  hint: Text(l10n.instrument),
                  onChanged: track.loading
                      ? null
                      : (program) {
                          if (program != null && program != track.program) {
                            onInstrument(program);
                          }
                        },
                  items: [
                    for (final i in offered)
                      DropdownMenuItem(value: i.program, child: Text(i.name)),
                  ],
                ),
              Row(
                children: [
                  const Icon(Icons.volume_up, size: 18),
                  Expanded(
                    child: Slider(value: track.volume, onChanged: onVolume),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

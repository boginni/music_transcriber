import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/synth_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/timing_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../controllers/player_store.dart';
import 'transport_component.dart';

/// The playback bar under the sheet: transport, position, speed, bar
/// counter, and the keyboard shortcuts.
class PlayerPanelComponent extends StatelessWidget {
  const PlayerPanelComponent({
    super.key,
    required this.store,
    required this.timing,
    required this.onTogglePlay,
    required this.onStop,
    required this.onSkip,
    required this.onSeek,
    required this.onSpeed,
  });

  /// Playback speeds offered (1: as transcribed).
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

  final PlayerStore store;
  final TimingEntity timing;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;
  final ValueChanged<Duration> onSkip;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<double> onSpeed;

  static String _format(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final length = store.length;
    final position = store.position;
    final empty = length == Duration.zero;
    return Padding(
      padding: const .fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            children: [
              TransportComponent(
                store: store,
                onTogglePlay: onTogglePlay,
                onStop: onStop,
                onSkip: onSkip,
              ),
              const SizedBox(width: 12),
              Text('${_format(position)} / ${_format(length)}'),
              Expanded(
                child: Slider(
                  value: position.inMilliseconds
                      .clamp(0, length.inMilliseconds)
                      .toDouble(),
                  max: length.inMilliseconds.toDouble().clamp(
                    1,
                    double.infinity,
                  ),
                  onChanged: empty
                      ? null
                      : (v) => onSeek(Duration(milliseconds: v.round())),
                ),
              ),
              _speedMenu(context),
              SizedBox(
                width: 110,
                child: Text(
                  context.l10n.bar_x(timing.barAt(store.audibleSeconds)),
                  style: context.textTheme.titleMedium,
                ),
              ),
              if (store.loading)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (store.speed != 1 &&
              store.tracks.any((t) => t.silencedAt(store.speed)))
            Text(
              context.l10n.recordings_silenced((store.speed * 100).round()),
              style: context.textTheme.bodySmall,
            ),
          Text(
            context.l10n.keyboard_hints,
            key: const ValueKey('keyboard-hints'),
            style: context.textTheme.bodySmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

extension on PlayerPanelComponent {
  Widget _speedMenu(BuildContext context) {
    final l10n = context.l10n;
    String label(double speed) => l10n.speed_value(
      (speed * 100).round(),
      (timing.bpm * speed).round(),
    );
    return PopupMenuButton<double>(
      tooltip: l10n.speed_tooltip,
      initialValue: store.speed,
      onSelected: onSpeed,
      itemBuilder: (context) => [
        for (final s in PlayerPanelComponent.speeds)
          PopupMenuItem(value: s, child: Text(label(s))),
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
              color: store.speed == 1 ? null : context.colorScheme.primary,
            ),
            Text(
              label(store.speed),
              style: store.speed == 1
                  ? null
                  : TextStyle(color: context.colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// One strip per track (the instruments panel).
class MixerComponent extends StatelessWidget {
  const MixerComponent({
    super.key,
    required this.store,
    required this.instruments,
    required this.onSource,
    required this.onVolume,
    required this.onInstrument,
    this.partColors = const {},
  });

  final PlayerStore store;
  final List<SynthInstrumentEntity> instruments;

  /// Each part's color on the sheet, for its strip.
  final Map<String, Color> partColors;
  final void Function(MixTrack track, TrackSource source) onSource;
  final void Function(MixTrack track, double volume) onVolume;
  final void Function(MixTrack track, int program) onInstrument;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in store.tracks)
          TrackStripComponent(
            track: t,
            color: partColors[t.id],
            instruments: instruments,
            onSource: (s) => onSource(t, s),
            onVolume: (v) => onVolume(t, v),
            onInstrument: (p) => onInstrument(t, p),
          ),
      ],
    );
  }
}

/// One track: what it plays, with which instrument, how loud.
class TrackStripComponent extends StatelessWidget {
  const TrackStripComponent({
    super.key,
    required this.track,
    required this.instruments,
    required this.onSource,
    this.color,
    required this.onVolume,
    required this.onInstrument,
  });

  final MixTrack track;

  /// The part's color on the sheet.
  final Color? color;
  final List<SynthInstrumentEntity> instruments;
  final ValueChanged<TrackSource> onSource;
  final ValueChanged<double> onVolume;
  final ValueChanged<int> onInstrument;

  String _name(BuildContext context) => switch (track.id) {
    MixTrack.mixId when !track.hasSynth => context.l10n.full_recording,
    MixTrack.drumsId when !track.hasSynth => context.l10n.drums,
    _ => track.name,
  };

  @override
  Widget build(BuildContext context) {
    final hasSynth = track.hasSynth;
    final known = instruments.any((i) => i.program == track.program);
    return Card.outlined(
      margin: .zero,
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
                  Text(_name(context), style: context.textTheme.titleSmall),
                ],
              ),
              SegmentedButton<TrackSource>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(
                    value: TrackSource.off,
                    label: Text(context.l10n.source_off),
                  ),
                  if (hasSynth)
                    ButtonSegment(
                      value: TrackSource.synth,
                      label: Text(context.l10n.source_synth),
                      tooltip: context.l10n.source_synth_tooltip,
                    ),
                  if (track.originalUrl != null)
                    ButtonSegment(
                      value: TrackSource.original,
                      label: Text(context.l10n.source_original),
                      tooltip: context.l10n.source_original_tooltip,
                    ),
                ],
                selected: {track.source},
                onSelectionChanged: (s) => onSource(s.first),
              ),
              if (hasSynth)
                DropdownButton<int>(
                  isExpanded: true,
                  isDense: true,
                  value: known ? track.program : null,
                  hint: Text(context.l10n.instrument),
                  onChanged: track.loading
                      ? null
                      : (p) {
                          if (p != null && p != track.program) {
                            onInstrument(p);
                          }
                        },
                  items: [
                    for (final i in instruments)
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

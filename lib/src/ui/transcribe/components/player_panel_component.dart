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
    required this.onShow,
    this.partColors = const {},
    this.notes = const {},
    this.hiddenParts = const {},
    this.hideDisabled = false,
    this.onHideDisabled,
    this.hideMuted = false,
    this.onHideMuted,
  });

  /// Muted parts are left off the sheet.
  final bool hideMuted;
  final ValueChanged<bool>? onHideMuted;

  final PlayerStore store;

  /// Leave out the tracks that are off (see [TrackStripComponent.enabled]).
  final bool hideDisabled;
  final ValueChanged<bool>? onHideDisabled;
  final List<SynthInstrumentEntity> instruments;

  /// Notes per part on the sheet.
  final Map<String, int> notes;

  /// Parts hidden from the sheet (they still play).
  final Set<String> hiddenParts;
  final void Function(MixTrack track, bool shown) onShow;

  /// Each part's color on the sheet, for its strip.
  final Map<String, Color> partColors;
  final void Function(MixTrack track, TrackSource source) onSource;
  final void Function(MixTrack track, double volume) onVolume;
  final void Function(MixTrack track, int program) onInstrument;

  bool? _shown(MixTrack t) =>
      notes.containsKey(t.id) ? !hiddenParts.contains(t.id) : null;

  @override
  Widget build(BuildContext context) {
    final tracks = [
      for (final t in store.tracks)
        if (!hideDisabled || TrackStripComponent.isEnabled(t, _shown(t))) t,
    ];
    final off = store.tracks.length - tracks.length;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        if (onHideMuted case final onHide?)
          SwitchListTile(
            key: const ValueKey('hide-muted'),
            contentPadding: .zero,
            dense: true,
            title: Text(context.l10n.hide_muted_on_sheet),
            value: hideMuted,
            onChanged: onHide,
          ),
        if (onHideDisabled case final onHide?)
          SwitchListTile(
            key: const ValueKey('hide-disabled'),
            contentPadding: .zero,
            dense: true,
            title: Text(context.l10n.hide_disabled),
            subtitle: hideDisabled && off > 0
                ? Text(context.l10n.tracks_hidden(off))
                : null,
            value: hideDisabled,
            onChanged: onHide,
          ),
        for (final t in tracks)
          TrackStripComponent(
            key: ValueKey('strip-${t.id}'),
            track: t,
            color: partColors[t.id],
            notes: notes[t.id],
            shown: _shown(t),
            onShow: (shown) => onShow(t, shown),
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
    this.notes,
    this.shown,
    this.onShow,
    required this.onVolume,
    required this.onInstrument,
  });

  final MixTrack track;

  /// Its notes on the sheet (null: not a sheet part).
  final int? notes;

  /// Whether the sheet shows it (null: not a sheet part, no eye).
  final bool? shown;
  final ValueChanged<bool>? onShow;

  /// The part's color on the sheet.
  final Color? color;
  final List<SynthInstrumentEntity> instruments;
  final ValueChanged<TrackSource> onSource;
  final ValueChanged<double> onVolume;
  final ValueChanged<int> onInstrument;

  /// On: it plays and (a sheet part) its eye is open.
  static bool isEnabled(MixTrack track, bool? shown) =>
      track.source != TrackSource.off && shown != false;

  bool get enabled => isEnabled(track, shown);

  String _name(BuildContext context) => switch (track.id) {
    MixTrack.mixId when !track.hasSynth => context.l10n.full_recording,
    MixTrack.drumsId when !track.hasSynth => context.l10n.drums,
    _ => track.name,
  };

  @override
  Widget build(BuildContext context) {
    final hasSynth = track.hasSynth;
    final known = instruments.any((i) => i.program == track.program);
    final on = enabled;
    final scheme = context.colorScheme;
    final tint = color ?? scheme.primary;
    // On: tinted with the part's color, outlined in it, with a soft
    // shadow. Off: a plain card, so which are on shows at a glance.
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
                      context.l10n.notes_count(n),
                      style: context.textTheme.bodySmall?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (shown case final shown?)
                    IconButton(
                      key: ValueKey('eye-${track.id}'),
                      visualDensity: VisualDensity.compact,
                      tooltip: shown
                          ? context.l10n.hide_on_sheet
                          : context.l10n.show_on_sheet,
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
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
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

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/synth_instrument_entity.dart';
import '../../player/controllers/mix_track.dart';
import '../controllers/sheet_view_store.dart';
import 'track_strip_widget.dart';

class MixerComponent extends StatelessWidget {
  const MixerComponent({
    super.key,
    required this.tracks,
    required this.view,
    required this.instruments,
    required this.notes,
    required this.partColors,
    required this.onHideMuted,
    required this.onHideDisabled,
    required this.onShow,
    required this.onSource,
    required this.onVolume,
    required this.onInstrument,
  });

  final List<MixTrack> tracks;
  final SheetViewStoreState view;
  final List<SynthInstrumentEntity> instruments;
  final Map<String, int> notes;
  final Map<String, Color> partColors;
  final ValueChanged<bool> onHideMuted;
  final ValueChanged<bool> onHideDisabled;
  final void Function(String trackId, bool shown) onShow;
  final void Function(String trackId, TrackSource source) onSource;
  final void Function(String trackId, double volume) onVolume;
  final void Function(String trackId, int program) onInstrument;

  bool? _shown(MixTrack track) =>
      notes.containsKey(track.id) ? !view.hiddenParts.contains(track.id) : null;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final listed = [
      for (final t in tracks)
        if (!view.hideDisabled || TrackStripWidget.isEnabled(t, _shown(t))) t,
    ];
    final hidden = tracks.length - listed.length;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        SwitchListTile(
          key: const ValueKey('hide-muted'),
          contentPadding: .zero,
          dense: true,
          title: Text(l10n.hide_muted_parts_on_the_sheet),
          value: view.hideMuted,
          onChanged: onHideMuted,
        ),
        SwitchListTile(
          key: const ValueKey('hide-disabled'),
          contentPadding: .zero,
          dense: true,
          title: Text(l10n.hide_the_ones_that_are_off),
          subtitle: view.hideDisabled && hidden > 0
              ? Text(l10n.x_hidden(hidden))
              : null,
          value: view.hideDisabled,
          onChanged: onHideDisabled,
        ),
        for (final t in listed)
          TrackStripWidget(
            key: ValueKey('strip-${t.id}'),
            track: t,
            color: partColors[t.id],
            notes: notes[t.id],
            shown: _shown(t),
            onShow: (shown) => onShow(t.id, shown),
            instruments: instruments,
            onSource: (source) => onSource(t.id, source),
            onVolume: (volume) => onVolume(t.id, volume),
            onInstrument: (program) => onInstrument(t.id, program),
          ),
      ],
    );
  }
}

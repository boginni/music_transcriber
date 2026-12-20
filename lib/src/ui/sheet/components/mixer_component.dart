import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:music_synth/music_synth.dart';

import '../../player/controllers/mix_track_ids.dart';
import '../controllers/sheet_view_store.dart';

class MixerComponent extends StatelessWidget {
  const MixerComponent({
    super.key,
    required this.tracks,
    required this.sound,
    required this.onSound,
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
    required this.onTranscribeDrums,
  });

  final List<MixTrackEntity> tracks;
  final SynthSoundEnum sound;
  final ValueChanged<SynthSoundEnum> onSound;
  final SheetViewStoreState view;
  final List<SynthInstrumentEntity> instruments;
  final Map<String, int> notes;
  final Map<String, Color> partColors;
  final ValueChanged<bool> onHideMuted;
  final ValueChanged<bool> onHideDisabled;
  final void Function(String trackId, bool shown) onShow;
  final void Function(String trackId, TrackSourceEnum source) onSource;
  final void Function(String trackId, double volume) onVolume;
  final void Function(String trackId, int program) onInstrument;
  final VoidCallback onTranscribeDrums;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shownTracks = {
      for (final id in notes.keys) id: !view.hiddenParts.contains(id),
    };

    final listed = tracks.where((track) {
      final isShown = track.isOn(shown: shownTracks[track.id]);

      return view.hideDisabled == false || isShown;
    }).toList();
    final recordingIds = tracks
        .where((track) => track.hasSynth == false)
        .map((track) => track.id)
        .toSet();
    final hidden = tracks.length - listed.length;

    return SynthMixerComponent(
      tracks: listed,
      sound: sound,
      instruments: instruments,
      texts: SynthMixerTextsEntity(
        instrumentSounds: l10n.instrument_sounds,
        soundFont: l10n.soundfont,
        soundFontTooltip: l10n.recorded_instrument_samples,
        simpleSynth: l10n.simple_synth,
        simpleSynthTooltip: l10n.light_synthesized_tones,
        off: l10n.off,
        synth: l10n.synth,
        synthTooltip: l10n.play_the_transcribed_notes,
        original: l10n.original,
        originalTooltip: l10n.play_the_real_recording,
        instrument: l10n.instrument,
        hideOnSheet: l10n.hide_on_the_sheet,
        showOnSheet: l10n.show_on_the_sheet,
        xNotes: l10n.x_notes,
      ),
      names: {
        if (recordingIds.contains(mixTrackId)) mixTrackId: l10n.full_recording,
        if (recordingIds.contains(drumsTrackId)) drumsTrackId: l10n.drums,
      },
      colors: partColors,
      notes: notes,
      shown: shownTracks,
      onShow: onShow,
      actions: {
        if (recordingIds.contains(drumsTrackId))
          drumsTrackId: Tooltip(
            message: l10n.transcribe_the_separated_drums_into_notes,
            child: TextButton.icon(
              key: const ValueKey('transcribe-$drumsTrackId'),
              onPressed: onTranscribeDrums,
              icon: const Icon(Icons.music_note_outlined),
              label: Text(l10n.write_the_drums),
            ),
          ),
      },
      onSound: onSound,
      onSource: onSource,
      onVolume: onVolume,
      onInstrument: onInstrument,
      options: [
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
      ],
    );
  }
}

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../player/controllers/player_store.dart';
import 'clip_actions_component.dart';
import 'clip_playback_component.dart';
import 'clip_range_component.dart';
import 'waveform_selector_component.dart';

class RecordingClipComponent extends StatelessWidget {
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
  final void Function(Duration start, Duration end) onSelect;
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
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final position = player.position;

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Text(l10n.drag_over_the_waveform_to_select_a_part),
        const SizedBox(height: 16),
        WaveformSelectorComponent(
          recording: recording,
          selection: selection,
          position: position,
          onSelect: onSelect,
          onSeek: onSeek,
        ),
        ClipRangeComponent(
          selection: selection,
          position: position,
          total: recording.duration,
          onSelect: onSelect,
        ),
        const SizedBox(height: 16),
        ClipPlaybackComponent(
          player: player,
          skipBy: skipBy,
          onTogglePlay: onTogglePlay,
          onStop: onStop,
          onSkip: onSkip,
          onPlayClip: onPlayClip,
        ),
        const SizedBox(height: 24),
        ClipActionsComponent(
          onAnalyze: onAnalyze,
          onTranscribeRaw: onTranscribeRaw,
          onTranscribeStems: onTranscribeStems,
          onChooseInstruments: onChooseInstruments,
        ),
      ],
    );
  }
}

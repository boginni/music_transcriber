import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../controllers/player_store.dart';
import 'clip_preview_component.dart';
import 'gpu_status_component.dart';
import 'separation_mode_l10n.dart';
import 'task_progress_l10n.dart';

/// An analyzed part: its style, the recommended way to transcribe it
/// (starred), and how long it will take. Isolating lists the instruments
/// found to tick; the raw recording shows the part, playable (the
/// recommended instruments are still named to the engine).
class ClipAnalysisComponent extends StatefulWidget {
  const ClipAnalysisComponent({
    super.key,
    required this.detection,
    required this.recording,
    required this.clip,
    required this.player,
    required this.onPlay,
    required this.onPause,
    required this.onSeek,
    required this.separation,
    required this.initial,
    required this.fast,
    required this.status,
    required this.onTranscribe,
    required this.onBack,
    required this.onCancel,
  });

  final InstrumentDetectionEntity detection;

  /// The part analyzed, previewed when transcribing the raw recording.
  final RecordingEntity recording;
  final ClipEntity clip;
  final PlayerStore player;
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final ValueChanged<Duration> onSeek;
  final SeparationMode separation;
  final Set<String> initial;

  /// MuScriptor's fast mode (shortens the estimate).
  final bool fast;
  final ServerStatusEntity? status;

  /// On to the transcription's setup (models, labels).
  final void Function(Set<String> chosen, SeparationMode separation)
  onTranscribe;

  /// To choosing the part of the recording.
  final VoidCallback onBack;
  final VoidCallback onCancel;

  @override
  State<ClipAnalysisComponent> createState() => _ClipAnalysisComponentState();
}

class _ClipAnalysisComponentState extends State<ClipAnalysisComponent> {
  late final Set<String> _chosen = {...widget.initial};

  /// Chosen by hand: the instruments list can be filtered by name.
  String _filter = '';
  late SeparationMode _separation = widget.separation;

  bool get _isolating => _separation == SeparationMode.instruments;

  /// What's sent: drums only matter when isolating (for playback).
  Set<String> get _sent =>
      _isolating ? _chosen : _chosen.where((id) => id != 'drums').toSet();

  bool get _canTranscribe => !_isolating || _chosen.any((id) => id != 'drums');

  String _style(BuildContext context) {
    final l10n = context.l10n;
    return switch (widget.detection.style) {
      null => l10n.style_unclear,
      final style => l10n.sounds_like(switch (style) {
        MusicStyle.electronic => l10n.style_electronic,
        MusicStyle.rockPop => l10n.style_rock_pop,
        MusicStyle.jazz => l10n.style_jazz,
        MusicStyle.orchestral => l10n.style_orchestral,
        MusicStyle.soloPiano => l10n.style_solo_piano,
      }),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detection = widget.detection;
    final manual = detection.manual;
    final recommended = detection.recommended;
    final filter = _filter.trim().toLowerCase();
    final listed = [
      for (final i in detection.instruments)
        if (filter.isEmpty ||
            _chosen.contains(i.id) ||
            i.name.toLowerCase().contains(filter))
          i,
    ];
    final estimate = detection.estimate.forMode(
      _separation,
      _sent,
      fast: widget.fast,
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const .all(24),
          children: [
            Text(
              manual
                  ? l10n.manual_title(detection.title)
                  : l10n.analysis_title(detection.title),
              style: context.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (manual)
              Text(l10n.manual_content)
            else
              Text(_style(context), style: context.textTheme.titleMedium),
            if (recommended != null)
              Text(switch (recommended.reason) {
                RecommendationReason.electronic => l10n.reason_electronic,
                RecommendationReason.solo => l10n.reason_solo,
                RecommendationReason.ensemble => l10n.reason_ensemble,
              }),
            const SizedBox(height: 16),
            SegmentedButton<SeparationMode>(
              showSelectedIcon: false,
              segments: [
                for (final mode in SeparationMode.values)
                  ButtonSegment(
                    value: mode,
                    label: Text(
                      mode == recommended?.separation
                          ? '${mode.label(context)} · ${l10n.recommended}'
                          : mode.label(context),
                    ),
                    icon: mode == recommended?.separation
                        ? const Icon(Icons.star, size: 16)
                        : null,
                  ),
              ],
              selected: {_separation},
              onSelectionChanged: (s) => setState(() => _separation = s.first),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    !_canTranscribe
                        ? l10n.choose_needs_pitched
                        : manual
                        ? l10n.instruments_chosen(_chosen.length)
                        : l10n.estimated_time(formatDuration(estimate)),
                    style: _canTranscribe
                        ? null
                        : TextStyle(color: context.colorScheme.error),
                  ),
                ),
                TextButton(
                  onPressed: widget.onCancel,
                  child: Text(l10n.cancel),
                ),
                OutlinedButton(
                  onPressed: widget.onBack,
                  child: Text(l10n.back),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _canTranscribe
                      ? () => widget.onTranscribe(_sent, _separation)
                      : null,
                  child: Text(l10n.start_transcription),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_separation == SeparationMode.stems)
              Text(l10n.stems_fixed)
            else if (_separation == SeparationMode.none) ...[
              ClipPreviewComponent(
                recording: widget.recording,
                clip: widget.clip,
                player: widget.player,
                onPlay: widget.onPlay,
                onPause: widget.onPause,
                onSeek: widget.onSeek,
              ),
              if (_sent.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.raw_instruments_named(
                    [
                      for (final i in detection.instruments)
                        if (_sent.contains(i.id)) i.name,
                    ].join(', '),
                  ),
                  style: context.textTheme.bodySmall,
                ),
              ],
            ] else ...[
              Text(
                _isolating && !manual
                    ? l10n.instruments_to_isolate(
                        formatDuration(detection.estimate.isolate),
                      )
                    : _isolating
                    ? l10n.instruments_to_isolate_manual
                    : l10n.instruments_to_name,
                style: context.textTheme.titleSmall,
              ),
              if (manual)
                Padding(
                  padding: const .only(top: 8),
                  child: TextField(
                    key: const ValueKey('instrument-filter'),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: l10n.filter_instruments,
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _filter = v),
                  ),
                )
              else
                Text(
                  l10n.detector_overhears,
                  style: context.textTheme.bodySmall,
                ),
              for (final i in listed)
                CheckboxListTile(
                  key: ValueKey('instrument-${i.id}'),
                  value: _chosen.contains(i.id),
                  onChanged: (v) => setState(
                    () => v ?? false ? _chosen.add(i.id) : _chosen.remove(i.id),
                  ),
                  title: Text(i.name),
                  subtitle: Text(
                    [
                      if (i.share > 0)
                        l10n.instrument_share((i.share * 100).round()),
                      if (i.isDrums) l10n.drums_playback_only,
                    ].join(' · '),
                  ),
                  secondary: manual
                      ? null
                      : SizedBox(
                          width: 48,
                          child: LinearProgressIndicator(
                            value: i.share,
                            minHeight: 4,
                          ),
                        ),
                ),
            ],
            const SizedBox(height: 16),
            Center(child: GpuStatusComponent(status: widget.status)),
          ],
        ),
      ),
    );
  }
}

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/label_mode.dart';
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

  /// [labels]: how each isolated instrument is labelled to MuScriptor.
  final void Function(
    Set<String> chosen,
    SeparationMode separation, {
    Map<String, LabelMode> labels,
  })
  onTranscribe;

  /// To choosing the part of the recording.
  final VoidCallback onBack;
  final VoidCallback onCancel;

  @override
  State<ClipAnalysisComponent> createState() => _ClipAnalysisComponentState();
}

class _ClipAnalysisComponentState extends State<ClipAnalysisComponent> {
  late final Set<String> _chosen = {...widget.initial};
  late SeparationMode _separation = widget.separation;

  bool get _isolating => _separation == SeparationMode.instruments;

  /// How every isolated instrument is labelled, unless set apart.
  LabelMode _defaultLabels = LabelMode.all;

  /// Instruments labelled differently from [_defaultLabels].
  final Map<String, LabelMode> _labels = {};

  LabelMode _labelsOf(String id) => _labels[id] ?? _defaultLabels;

  /// Each chosen pitched instrument's labelling.
  Map<String, LabelMode> get _sentLabels => {
    for (final id in _chosen)
      if (id != 'drums') id: _labelsOf(id),
  };

  void _setDefaultLabels(LabelMode mode) => setState(() {
    _defaultLabels = mode;
    _labels.removeWhere((_, m) => m == mode);
  });

  void _setLabels(String id, LabelMode? mode) => setState(() {
    mode == null || mode == _defaultLabels
        ? _labels.remove(id)
        : _labels[id] = mode;
  });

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
    final recommended = detection.recommended;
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
              l10n.analysis_title(detection.title),
              style: context.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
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
                    _canTranscribe
                        ? l10n.estimated_time(formatDuration(estimate))
                        : l10n.choose_needs_pitched,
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
                      ? () => widget.onTranscribe(
                          _sent,
                          _separation,
                          labels: _isolating ? _sentLabels : const {},
                        )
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
                _isolating
                    ? l10n.instruments_to_isolate(
                        formatDuration(detection.estimate.isolate),
                      )
                    : l10n.instruments_to_name,
                style: context.textTheme.titleSmall,
              ),
              Text(
                l10n.detector_overhears,
                style: context.textTheme.bodySmall,
              ),
              if (_isolating) ...[
                const SizedBox(height: 8),
                Tooltip(
                  message: l10n.labels_tooltip,
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(l10n.labels_default),
                      DropdownButton<LabelMode>(
                        key: const ValueKey('labels-default'),
                        value: _defaultLabels,
                        onChanged: (m) => _setDefaultLabels(m!),
                        items: [
                          for (final m in LabelMode.values)
                            DropdownMenuItem(
                              value: m,
                              child: Text(labelModeName(context, m)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              for (final i in detection.instruments)
                CheckboxListTile(
                  key: ValueKey('instrument-${i.id}'),
                  value: _chosen.contains(i.id),
                  onChanged: (v) => setState(
                    () => v ?? false ? _chosen.add(i.id) : _chosen.remove(i.id),
                  ),
                  title: _isolating && !i.isDrums && _chosen.contains(i.id)
                      ? Row(
                          children: [
                            Expanded(flex: 2, child: Text(i.name)),
                            Flexible(
                              flex: 3,
                              child: _LabelsDropdown(
                                key: ValueKey('labels-${i.id}'),
                                value: _labels[i.id],
                                byDefault: _defaultLabels,
                                onChanged: (m) => _setLabels(i.id, m),
                              ),
                            ),
                          ],
                        )
                      : Text(i.name),
                  subtitle: Text(
                    [
                      if (i.share > 0)
                        l10n.instrument_share((i.share * 100).round()),
                      if (i.isDrums) l10n.drums_playback_only,
                    ].join(' · '),
                  ),
                  secondary: SizedBox(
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

/// "All chosen instruments" / "Only itself" / "No labels".
String labelModeName(BuildContext context, LabelMode mode) => switch (mode) {
  LabelMode.all => context.l10n.labels_all,
  LabelMode.own => context.l10n.labels_own,
  LabelMode.none => context.l10n.labels_none,
};

/// An instrument's labelling: the default (null) or its own, which stands
/// out.
class _LabelsDropdown extends StatelessWidget {
  const _LabelsDropdown({
    super.key,
    required this.value,
    required this.byDefault,
    required this.onChanged,
  });

  final LabelMode? value;
  final LabelMode byDefault;
  final ValueChanged<LabelMode?> onChanged;

  @override
  Widget build(BuildContext context) {
    final changed = value != null;
    final style = changed
        ? TextStyle(
            color: context.colorScheme.primary,
            fontWeight: FontWeight.w600,
          )
        : null;
    return DropdownButton<LabelMode?>(
      value: value,
      isDense: true,
      isExpanded: true,
      underline: const SizedBox.shrink(),
      icon: Icon(changed ? Icons.label_important : Icons.arrow_drop_down),
      onChanged: onChanged,
      items: [
        DropdownMenuItem(
          child: Text(
            context.l10n.labels_by_default(labelModeName(context, byDefault)),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        for (final m in LabelMode.values)
          if (m != byDefault)
            DropdownMenuItem(
              value: m,
              child: Text(
                labelModeName(context, m),
                style: style,
                overflow: TextOverflow.ellipsis,
              ),
            ),
      ],
    );
  }
}

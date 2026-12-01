import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../app/extensions/context_extensions.dart';
import 'gpu_status_component.dart';
import 'task_progress_l10n.dart';

/// The instruments found in a recording: the user ticks which to isolate
/// and transcribe, seeing how long that will take.
class InstrumentChoiceComponent extends StatefulWidget {
  const InstrumentChoiceComponent({
    super.key,
    required this.detection,
    required this.initial,
    required this.fast,
    required this.status,
    required this.onTranscribe,
    required this.onBack,
    required this.onCancel,
  });

  final InstrumentDetectionEntity detection;
  final Set<String> initial;

  /// MuScriptor's fast mode (shortens the estimate).
  final bool fast;
  final ServerStatusEntity? status;
  final ValueChanged<Set<String>> onTranscribe;

  /// To choosing the part of the recording.
  final VoidCallback onBack;
  final VoidCallback onCancel;

  @override
  State<InstrumentChoiceComponent> createState() =>
      _InstrumentChoiceComponentState();
}

class _InstrumentChoiceComponentState extends State<InstrumentChoiceComponent> {
  late final Set<String> _chosen = {...widget.initial};

  bool get _hasPitched => _chosen.any((id) => id != 'drums');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detection = widget.detection;
    final estimate = detection.estimate.forChoice(_chosen, fast: widget.fast);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const .all(24),
          children: [
            Text(
              l10n.choose_instruments_title(detection.title),
              style: context.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.choose_instruments_text(
                formatDuration(detection.estimate.isolate),
              ),
            ),
            const SizedBox(height: 16),
            for (final i in detection.instruments)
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
                secondary: SizedBox(
                  width: 48,
                  child: LinearProgressIndicator(value: i.share, minHeight: 4),
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _hasPitched
                        ? l10n.estimated_time(formatDuration(estimate))
                        : l10n.choose_needs_pitched,
                    style: _hasPitched
                        ? null
                        : TextStyle(color: context.colorScheme.error),
                  ),
                ),
                TextButton(
                  onPressed: widget.onCancel,
                  child: Text(l10n.cancel),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _hasPitched
                      ? () => widget.onTranscribe({..._chosen})
                      : null,
                  child: Text(l10n.transcribe_chosen(_chosen.length)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(child: GpuStatusComponent(status: widget.status)),
          ],
        ),
      ),
    );
  }
}

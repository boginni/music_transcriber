import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/music_style_extensions.dart';
import '../../app/extensions/separation_mode_extensions.dart';
import '../controllers/instruments_store.dart';

class InstrumentsChoiceComponent extends StatelessWidget {
  const InstrumentsChoiceComponent({
    super.key,
    required this.state,
    required this.preview,
    required this.onSeparation,
    required this.onChoose,
    required this.onFilter,
    required this.onContinue,
    required this.onBack,
  });

  final InstrumentsStoreSuccessState state;
  final Widget preview;
  final ValueChanged<SeparationMode> onSeparation;
  final void Function(String id, bool chosen) onChoose;
  final ValueChanged<String> onFilter;
  final VoidCallback onContinue;
  final VoidCallback onBack;

  String _style(BuildContext context) {
    final l10n = context.l10n;
    return switch (state.detection.style) {
      null => l10n.style_unclear,
      final style => l10n.sounds_like(style.label(context)),
    };
  }

  String _reason(BuildContext context, RecommendationReason reason) {
    final l10n = context.l10n;
    return switch (reason) {
      RecommendationReason.electronic => l10n.reason_electronic,
      RecommendationReason.solo => l10n.reason_solo,
      RecommendationReason.ensemble => l10n.reason_ensemble,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detection = state.detection;
    final manual = detection.manual;
    final recommended = detection.recommended;
    final canContinue = state.canContinue;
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
            if (recommended != null) Text(_reason(context, recommended.reason)),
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
              selected: {state.separation},
              onSelectionChanged: (s) => onSeparation(s.first),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    !canContinue
                        ? l10n.choose_needs_pitched
                        : manual
                        ? l10n.instruments_chosen(state.chosen.length)
                        : l10n.estimated_time(state.estimate.clockTime),
                    style: canContinue
                        ? null
                        : TextStyle(color: context.colorScheme.error),
                  ),
                ),
                OutlinedButton(onPressed: onBack, child: Text(l10n.back)),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('continue'),
                  onPressed: canContinue ? onContinue : null,
                  child: Text(l10n.start_transcription),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...switch (state.separation) {
              SeparationMode.stems => [Text(l10n.stems_fixed)],
              SeparationMode.none => [
                preview,
                if (state.sent.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.raw_instruments_named(
                      [
                        for (final i in detection.instruments)
                          if (state.sent.contains(i.id)) i.name,
                      ].join(', '),
                    ),
                    style: context.textTheme.bodySmall,
                  ),
                ],
              ],
              SeparationMode.instruments => _instruments(context),
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _instruments(BuildContext context) {
    final l10n = context.l10n;
    final detection = state.detection;
    final manual = detection.manual;
    return [
      Text(
        manual
            ? l10n.instruments_to_isolate_manual
            : l10n.instruments_to_isolate(detection.estimate.isolate.clockTime),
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
            onChanged: onFilter,
          ),
        )
      else
        Text(l10n.detector_overhears, style: context.textTheme.bodySmall),
      for (final i in state.listed)
        CheckboxListTile(
          key: ValueKey('instrument-${i.id}'),
          value: state.chosen.contains(i.id),
          onChanged: (v) => onChoose(i.id, v ?? false),
          title: Text(i.name),
          subtitle: Text(
            [
              if (i.share > 0) l10n.instrument_share((i.share * 100).round()),
              if (i.isDrums) l10n.drums_playback_only,
            ].join(' · '),
          ),
          secondary: manual
              ? null
              : SizedBox(
                  width: 48,
                  child: LinearProgressIndicator(value: i.share, minHeight: 4),
                ),
        ),
    ];
  }
}

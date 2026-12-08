import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/recommendation_reason_enum.dart';
import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';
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
    required this.filter,
    required this.ownParts,
    required this.onContinue,
    required this.onBack,
  });

  final InstrumentsStoreSuccessState state;
  final Widget preview;
  final ValueChanged<SeparationModeEnum> onSeparation;
  final void Function(String id, bool chosen) onChoose;
  final TextEditingController filter;
  final Widget ownParts;
  final VoidCallback onContinue;
  final VoidCallback onBack;

  String _style(BuildContext context) {
    final l10n = context.l10n;
    return switch (state.detection.style) {
      null => l10n.style_unclear,
      final style => l10n.sounds_like_x(style.label(context)),
    };
  }

  String _reason(BuildContext context, RecommendationReasonEnum reason) {
    final l10n = context.l10n;
    return switch (reason) {
      RecommendationReasonEnum.electronic =>
        l10n.recommended_the_raw_recording_with_the_instruments_named,
      RecommendationReasonEnum.solo => l10n.recommended_the_raw_recording,
      RecommendationReasonEnum.ensemble =>
        l10n.recommended_each_instrument_isolated,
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
                  ? l10n.instruments_in_x(detection.title)
                  : l10n.how_to_transcribe_x(detection.title),
              style: context.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (manual)
              Text(l10n.tick_the_instruments_that_play_in_this_part)
            else
              Text(_style(context), style: context.textTheme.titleMedium),
            if (recommended != null) Text(_reason(context, recommended.reason)),
            const SizedBox(height: 16),
            SegmentedButton<SeparationModeEnum>(
              showSelectedIcon: false,
              segments: [
                for (final mode in SeparationModeEnum.values)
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
                        ? l10n.choose_at_least_one_instrument_besides_drums
                        : manual
                        ? l10n.x_chosen(state.chosen.length + state.own.length)
                        : l10n.estimated_time_x(state.estimate.clockTime),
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
                  child: Text(l10n.transcribe),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...switch (state.separation) {
              SeparationModeEnum.stems => [
                Text(l10n.demucs_splits_the_recording_into_fixed_stems),
              ],
              SeparationModeEnum.none => [
                preview,
                if (state.sent.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.the_transcriber_is_told_about_x(
                      [
                        for (final i in detection.instruments)
                          if (state.sent.contains(i.id)) i.name,
                      ].join(', '),
                    ),
                    style: context.textTheme.bodySmall,
                  ),
                ],
              ],
              SeparationModeEnum.instruments => _instruments(context),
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
      ownParts,
      const SizedBox(height: 24),
      Text(
        manual
            ? l10n.instruments_to_isolate
            : l10n.instruments_to_isolate_about_x_each(
                detection.estimate.isolate.clockTime,
              ),
        style: context.textTheme.titleSmall,
      ),
      if (manual)
        Padding(
          padding: const .only(top: 8),
          child: TextField(
            key: const ValueKey('instrument-filter'),
            controller: filter,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: l10n.filter_instruments,
              isDense: true,
            ),
          ),
        )
      else
        Text(
          l10n.the_detector_also_hears_instruments_not_there,
          style: context.textTheme.bodySmall,
        ),
      for (final i in state.listedFor(filter.text))
        CheckboxListTile(
          key: ValueKey('instrument-${i.id}'),
          value: state.chosen.contains(i.id),
          onChanged: (v) => onChoose(i.id, v ?? false),
          title: Text(i.name),
          subtitle: Text(
            [
              if (i.share > 0)
                l10n.heard_in_x_percent_of_the_song((i.share * 100).round()),
              if (i.isDrums) l10n.written_on_a_percussion_staff,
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

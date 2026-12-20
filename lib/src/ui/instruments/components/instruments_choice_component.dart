import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/recommendation_reason_enum.dart';
import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/music_style_extensions.dart';
import '../../app/extensions/separation_mode_extensions.dart';
import '../controllers/instruments_store.dart';
import 'instruments_footer_component.dart';
import 'isolated_instruments_component.dart';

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

  String _styleText(BuildContext context) {
    final l10n = context.l10n;

    return switch (state.detection.style) {
      null => l10n.style_unclear,
      final style => l10n.sounds_like_x(style.label(context)),
    };
  }

  String _reasonText(BuildContext context, RecommendationReasonEnum reason) {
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
    final isManual = detection.manual;
    final recommended = detection.recommended;
    final sentInstruments = detection.instruments.where(
      (instrument) => state.sent.contains(instrument.id),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const .all(24),
          children: [
            Text(
              isManual
                  ? l10n.instruments_in_x(detection.title)
                  : l10n.how_to_transcribe_x(detection.title),
              style: context.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (isManual)
              Text(l10n.tick_the_instruments_that_play_in_this_part)
            else
              Text(_styleText(context), style: context.textTheme.titleMedium),
            if (recommended != null)
              Text(_reasonText(context, recommended.reason)),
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
            InstrumentsFooterComponent(
              state: state,
              onContinue: onContinue,
              onBack: onBack,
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
                        for (final instrument in sentInstruments)
                          instrument.name,
                      ].join(', '),
                    ),
                    style: context.textTheme.bodySmall,
                  ),
                ],
              ],
              SeparationModeEnum.instruments => [
                IsolatedInstrumentsComponent(
                  state: state,
                  filter: filter,
                  ownParts: ownParts,
                  onChoose: onChoose,
                ),
              ],
            },
          ],
        ),
      ),
    );
  }
}

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

class ClipActionsComponent extends StatelessWidget {
  const ClipActionsComponent({
    super.key,
    required this.onAnalyze,
    required this.onTranscribeRaw,
    required this.onTranscribeStems,
    required this.onChooseInstruments,
  });

  final VoidCallback onAnalyze;
  final VoidCallback onTranscribeRaw;
  final VoidCallback onTranscribeStems;
  final VoidCallback onChooseInstruments;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [
        Tooltip(
          message: l10n.skip_detection_the_engine_hears_the_whole_mix,
          child: OutlinedButton.icon(
            key: const ValueKey('transcribe-raw'),
            onPressed: onTranscribeRaw,
            icon: const Icon(Icons.graphic_eq),
            label: Text(l10n.transcribe_raw),
          ),
        ),
        Tooltip(
          message: l10n.skip_detection_demucs_splits_the_mix_into_fixed_stems,
          child: OutlinedButton.icon(
            key: const ValueKey('transcribe-stems'),
            onPressed: onTranscribeStems,
            icon: const Icon(Icons.call_split),
            label: Text(l10n.transcribe_demucs_stems),
          ),
        ),
        Tooltip(
          message: l10n.skip_detection_tick_the_instruments_yourself,
          child: OutlinedButton.icon(
            key: const ValueKey('choose-instruments'),
            onPressed: onChooseInstruments,
            icon: const Icon(Icons.checklist),
            label: Text(l10n.choose_instruments),
          ),
        ),
        FilledButton.icon(
          key: const ValueKey('analyze'),
          onPressed: onAnalyze,
          icon: const Icon(Icons.search),
          label: Text(l10n.detect_instruments),
        ),
      ],
    );
  }
}

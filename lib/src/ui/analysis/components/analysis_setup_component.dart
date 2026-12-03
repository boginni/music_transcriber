import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/model_size_extensions.dart';
import 'previous_analysis_tile.dart';

class AnalysisSetupComponent extends StatelessWidget {
  const AnalysisSetupComponent({
    super.key,
    required this.range,
    required this.detector,
    required this.previous,
    required this.onDetector,
    required this.onStart,
    required this.onUse,
    required this.onBack,
  });

  final ClipEntity range;
  final ModelSize detector;
  final List<AnalysisSummaryEntity> previous;
  final ValueChanged<ModelSize> onDetector;
  final VoidCallback onStart;
  final ValueChanged<AnalysisSummaryEntity> onUse;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const .all(24),
          children: [
            Text(l10n.analyze_setup_title, style: context.textTheme.titleLarge),
            Text(
              l10n.clip_range(
                range.start.clipTime,
                range.end.clipTime,
                range.length.clipTime,
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LabeledDropdown<ModelSize>(
                key: const ValueKey('detector'),
                label: l10n.detector_label,
                tooltip: l10n.detector_tooltip,
                value: detector,
                values: ModelSize.values,
                nameOf: (size) => size.detectorName(context),
                onChanged: onDetector,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: .end,
              spacing: 8,
              children: [
                OutlinedButton(onPressed: onBack, child: Text(l10n.back)),
                FilledButton.icon(
                  key: const ValueKey('start-analysis'),
                  onPressed: onStart,
                  icon: const Icon(Icons.search),
                  label: Text(l10n.start_analysis),
                ),
              ],
            ),
            if (previous.isNotEmpty) ...[
              const SizedBox(height: 32),
              Text(
                l10n.previous_analyses_title,
                style: context.textTheme.titleMedium,
              ),
              Text(l10n.previous_analyses_content),
              const SizedBox(height: 8),
              for (final analysis in previous)
                PreviousAnalysisTile(
                  analysis: analysis,
                  onUse: () => onUse(analysis),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

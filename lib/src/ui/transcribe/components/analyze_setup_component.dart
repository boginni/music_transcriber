import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../controllers/transcribe_options_store.dart';
import 'model_pickers_component.dart';
import 'project_component.dart';
import 'recording_clip_component.dart';

/// Before analyzing a part: which detector listens, and the start button;
/// or one of the part's earlier analyses, used as it is.
class AnalyzeSetupComponent extends StatelessWidget {
  const AnalyzeSetupComponent({
    super.key,
    required this.clip,
    required this.previous,
    required this.options,
    required this.onStart,
    required this.onUse,
    required this.onBack,
  });

  final ClipEntity clip;

  /// The part's earlier analyses, newest first.
  final List<AnalysisSummaryEntity> previous;
  final TranscribeOptionsStore options;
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
                formatClipTime(clip.start),
                formatClipTime(clip.end),
                formatClipTime(clip.length),
              ),
            ),
            const SizedBox(height: 16),
            DetectorPickerComponent(store: options),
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
              for (final a in previous)
                AnalysisTileComponent(
                  analysis: a,
                  onTap: () => onUse(a),
                  trailing: FilledButton.tonal(
                    key: ValueKey('use-${a.id}'),
                    onPressed: () => onUse(a),
                    child: Text(l10n.use_analysis),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

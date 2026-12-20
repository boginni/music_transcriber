import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/model_size_extensions.dart';
import '../../app/extensions/music_style_extensions.dart';
import '../../app/extensions/separation_mode_extensions.dart';

class PreviousAnalysisTile extends StatelessWidget {
  const PreviousAnalysisTile({
    super.key,
    required this.analysis,
    required this.onUse,
  });

  final AnalysisSummaryEntity analysis;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final recommended = analysis.recommended;
    final described = [
      analysis.style?.label(context) ?? l10n.style_unclear,
      if (recommended != null)
        l10n.recommends_x(recommended.shortLabel(context)),
      analysis.detector.detectorName(context),
    ].join(' · ');
    final created = DateFormat(
      'd MMM, HH:mm',
      context.locale.toLanguageTag(),
    ).format(analysis.created);

    return ListTile(
      key: ValueKey('analysis-${analysis.id}'),
      dense: true,
      leading: const Icon(Icons.search),
      title: Text(analysis.name.isNotEmpty ? analysis.name : described),
      subtitle: Text(
        [
          if (analysis.name.isNotEmpty) described,
          if (analysis.suggested.isNotEmpty)
            l10n.suggested_x(analysis.suggested.join(', ')),
          created,
        ].join(' · '),
      ),
      onTap: onUse,
      trailing: FilledButton.tonal(
        key: ValueKey('use-${analysis.id}'),
        onPressed: onUse,
        child: Text(l10n.use_this),
      ),
    );
  }
}

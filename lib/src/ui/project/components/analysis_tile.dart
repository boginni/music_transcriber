import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/model_size_extensions.dart';
import '../../app/extensions/music_style_extensions.dart';
import '../../app/extensions/separation_mode_extensions.dart';
import 'project_actions_params.dart';
import 'rename_delete_menu_widget.dart';

class AnalysisTile extends StatelessWidget {
  const AnalysisTile({
    super.key,
    required this.analysis,
    required this.actions,
  });

  final AnalysisSummaryEntity analysis;
  final ProjectActionsParams actions;

  String _describedText(BuildContext context) {
    final recommended = analysis.recommended;

    return [
      analysis.style?.label(context) ?? context.l10n.style_unclear,
      if (recommended != null)
        context.l10n.recommends_x(recommended.shortLabel(context)),
      analysis.detector.detectorName(context),
    ].join(' · ');
  }

  Future<void> _renameAnalysis(BuildContext context) async {
    final name = await NameDialog.show(
      context,
      title: context.l10n.rename,
      initial: analysis.name,
      label: context.l10n.name,
      saveLabel: context.l10n.save,
      cancelLabel: context.l10n.cancel,
    );

    if (name != null) {
      actions.onRenameAnalysis(analysis, name);
    }
  }

  Future<void> _deleteAnalysis(BuildContext context) async {
    final isConfirmed = await ConfirmDialog.show(
      context,
      title: context.l10n.delete_this_detection,
      content: context.l10n.transcriptions_made_from_it_are_kept,
      confirmLabel: context.l10n.delete,
      cancelLabel: context.l10n.cancel,
    );

    if (isConfirmed) {
      actions.onDeleteAnalysis(analysis);
    }
  }

  @override
  Widget build(BuildContext context) {
    final described = _describedText(context);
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
            context.l10n.suggested_x(analysis.suggested.join(', ')),
          created,
        ].join(' · '),
      ),
      onTap: () => actions.onOpenAnalysis(analysis),
      trailing: RenameDeleteMenuWidget(
        onRename: () => _renameAnalysis(context),
        onDelete: () => _deleteAnalysis(context),
      ),
    );
  }
}

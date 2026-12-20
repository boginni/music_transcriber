import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_cut_op_enum.dart';
import '../../../domain/dto/entities/lab/lab_cut_status_enum.dart';
import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../controllers/lab_cut_notes_store.dart';
import 'lab_derive_enum.dart';
import 'lab_derive_menu_widget.dart';
import 'lab_metrics_widget.dart';
import 'lab_notes_field.dart';
import 'lab_stars_widget.dart';

class LabCutCardComponent extends StatelessWidget {
  const LabCutCardComponent({
    super.key,
    required this.cut,
    required this.heard,
    required this.enabled,
    required this.onHear,
    required this.onRate,
    required this.notes,
    required this.onNote,
    required this.onDelete,
    required this.onDerive,
    this.depth = 0,
    this.source,
  });

  final LabCutEntity cut;

  final int depth;

  final LabCutEntity? source;

  final ValueChanged<LabDeriveEnum> onDerive;

  final bool heard;
  final bool enabled;
  final VoidCallback onHear;
  final ValueChanged<int> onRate;
  final LabCutNotesStore notes;
  final ValueChanged<String> onNote;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final isDone = cut.status == LabCutStatusEnum.done;
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: heard ? scheme.primaryContainer.withValues(alpha: 0.35) : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: heard ? scheme.primary : scheme.outlineVariant,
          width: heard ? 2 : 1,
        ),
      ),
      padding: const .fromLTRB(8, 8, 12, 8),
      child: Row(
        crossAxisAlignment: .start,
        spacing: 8,
        children: [
          IconButton.filledTonal(
            key: ValueKey('hear-${cut.id}'),
            isSelected: heard,
            tooltip: l10n.hear_this_one,
            onPressed: isDone ? onHear : null,
            icon: const Icon(Icons.headphones_outlined),
            selectedIcon: const Icon(Icons.headphones),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              spacing: 6,
              children: [
                Row(
                  children: [
                    if (cut.op == LabCutOpEnum.removeDrums)
                      const Padding(
                        padding: .only(right: 6),
                        child: Icon(Icons.filter_alt_outlined, size: 18),
                      ),
                    Expanded(
                      child: SelectableText(
                        labCutName(context, cut),
                        style: context.textTheme.titleMedium,
                      ),
                    ),
                    if (isDone) LabStarsWidget(cut: cut, onRate: onRate),
                    if (isDone)
                      LabDeriveMenuWidget(
                        key: ValueKey('derive-${cut.id}'),
                        enabled: enabled,
                        onDerive: onDerive,
                      ),
                    IconButton(
                      tooltip: l10n.remove_this_description,
                      visualDensity: VisualDensity.compact,
                      onPressed: enabled ? onDelete : null,
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                Text(
                  l10n.from_x(
                    source == null
                        ? l10n.original_clip
                        : labCutName(context, source!),
                  ),
                  style: context.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                switch (cut.status) {
                  LabCutStatusEnum.pending => Text(
                    l10n.not_extracted_yet,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  LabCutStatusEnum.failed => Text(
                    l10n.failed_x(cut.error),
                    style: TextStyle(color: scheme.error),
                  ),
                  LabCutStatusEnum.done => LabMetricsWidget(cut: cut),
                },
                if (isDone)
                  LabNotesField(
                    key: ValueKey('notes-${cut.id}'),
                    notes: notes,
                    onNote: onNote,
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.only(left: 32.0 * depth),
      child: card,
    );
  }
}

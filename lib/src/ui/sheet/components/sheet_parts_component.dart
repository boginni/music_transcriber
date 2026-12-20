import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../controllers/sheet_store.dart';

class SheetPartsComponent extends StatelessWidget {
  const SheetPartsComponent({
    super.key,
    required this.state,
    required this.onPart,
    required this.onSimplify,
    required this.onApply,
  });

  final SheetStoreReadyState state;
  final void Function(String partId, bool selected) onPart;
  final ValueChanged<bool> onSimplify;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: .center,
      children: [
        Text(l10n.on_the_sheet),

        for (final part in state.sheet.parts)
          FilterChip(
            key: ValueKey('part-${part.id}'),
            label: Text('${part.name} · ${part.noteCount}'),
            tooltip: l10n.x_notes_detected(part.noteCount),
            selected: state.selection.contains(part.id),
            onSelected: (isSelected) => onPart(part.id, isSelected),
          ),

        Row(
          mainAxisSize: .min,
          children: [
            Text(l10n.simplify),
            Switch(value: state.simplify, onChanged: onSimplify),
          ],
        ),
        FilledButton.tonalIcon(
          key: const ValueKey('update-sheet'),
          onPressed: state.canRescore ? onApply : null,
          icon: const Icon(Icons.auto_fix_high),
          label: Text(l10n.update_sheet),
        ),
      ],
    );
  }
}

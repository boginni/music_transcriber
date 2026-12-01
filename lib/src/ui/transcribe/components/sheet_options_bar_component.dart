import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../controllers/sheet_options_store.dart';

/// Which parts go on the sheet, and simplify; "Update sheet" applies them.
class SheetOptionsBarComponent extends StatelessWidget {
  const SheetOptionsBarComponent({
    super.key,
    required this.parts,
    required this.store,
    required this.enabled,
    required this.onApply,
  });

  final List<SheetPartEntity> parts;
  final SheetOptionsStore store;
  final bool enabled;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: .center,
        children: [
          Text(context.l10n.on_the_sheet),
          for (final p in parts)
            FilterChip(
              label: Text('${p.name} · ${p.noteCount}'),
              tooltip: context.l10n.notes_detected(p.noteCount),
              selected: store.selection.contains(p.id),
              onSelected: enabled
                  ? (on) => store.setPart(p.id, selected: on)
                  : null,
            ),
          const SizedBox(width: 16),
          Text(context.l10n.simplify),
          Switch(
            value: store.simplify,
            onChanged: enabled ? (v) => store.simplify = v : null,
          ),
          const SizedBox(width: 8),
          FilterChip(
            avatar: const Icon(Icons.abc),
            label: Text(context.l10n.note_names),
            tooltip: context.l10n.note_names_tooltip,
            selected: store.noteNames,
            onSelected: (on) => store.noteNames = on,
          ),
          const SizedBox(width: 8),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.view_agenda_outlined),
                tooltip: context.l10n.view_pages,
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.view_week_outlined),
                tooltip: context.l10n.view_line,
              ),
            ],
            selected: {store.horizontal},
            onSelectionChanged: (s) => store.horizontal = s.first,
          ),
          IconButton(
            tooltip: context.l10n.zoom_out,
            onPressed: store.canZoomOut ? store.zoomOut : null,
            icon: const Icon(Icons.zoom_out),
          ),
          TextButton(
            onPressed: store.resetZoom,
            child: Text('${(store.zoom * 100).round()}%'),
          ),
          IconButton(
            tooltip: context.l10n.zoom_in,
            onPressed: store.canZoomIn ? store.zoomIn : null,
            icon: const Icon(Icons.zoom_in),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            onPressed: enabled && store.changed && store.selection.isNotEmpty
                ? onApply
                : null,
            icon: const Icon(Icons.auto_fix_high),
            label: Text(context.l10n.update_sheet),
          ),
        ],
      ),
    );
  }
}

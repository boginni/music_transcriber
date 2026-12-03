import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../controllers/sheet_options_store.dart';

/// Which parts go on the sheet, and simplify; "Update sheet" applies them
/// (the instruments panel).
class SheetPartsComponent extends StatelessWidget {
  const SheetPartsComponent({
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
    return Wrap(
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
        Row(
          mainAxisSize: .min,
          children: [
            Text(context.l10n.simplify),
            Switch(
              value: store.simplify,
              onChanged: enabled ? (v) => store.simplify = v : null,
            ),
          ],
        ),
        FilledButton.tonalIcon(
          onPressed: enabled && store.changed && store.selection.isNotEmpty
              ? onApply
              : null,
          icon: const Icon(Icons.auto_fix_high),
          label: Text(context.l10n.update_sheet),
        ),
      ],
    );
  }
}

/// How the sheet looks: note names, pages or one line, page width, zoom
/// (above the sheet).
class SheetViewBarComponent extends StatelessWidget {
  const SheetViewBarComponent({super.key, required this.store});

  final SheetOptionsStore store;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .symmetric(horizontal: 16, vertical: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        crossAxisAlignment: .center,
        children: [
          FilterChip(
            avatar: const Icon(Icons.abc),
            label: Text(context.l10n.note_names),
            tooltip: context.l10n.note_names_tooltip,
            selected: store.noteNames,
            onSelected: (on) => store.noteNames = on,
          ),
          Tooltip(
            message: context.l10n.follow_playback_tooltip,
            child: Row(
              mainAxisSize: .min,
              spacing: 4,
              children: [
                Text(context.l10n.follow_playback),
                Switch(
                  key: const ValueKey('follow'),
                  value: store.follow,
                  onChanged: (on) => store.follow = on,
                ),
              ],
            ),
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
          if (!store.horizontal)
            SegmentedButton<SheetWidth>(
              key: const ValueKey('sheet-width'),
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                ButtonSegment(
                  value: SheetWidth.normal,
                  icon: const Icon(Icons.crop_portrait),
                  tooltip: context.l10n.width_normal,
                ),
                ButtonSegment(
                  value: SheetWidth.wide,
                  icon: const Icon(Icons.crop_landscape),
                  tooltip: context.l10n.width_wide,
                ),
                ButtonSegment(
                  value: SheetWidth.full,
                  icon: const Icon(Icons.fit_screen_outlined),
                  tooltip: context.l10n.width_full,
                ),
              ],
              selected: {store.width},
              onSelectionChanged: (s) => store.width = s.first,
            ),
          const SizedBox(width: 8),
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
        ],
      ),
    );
  }
}

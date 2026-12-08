import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../controllers/note_naming_enum.dart';
import '../controllers/sheet_view_store.dart';
import '../controllers/sheet_width_enum.dart';

class SheetViewBarComponent extends StatelessWidget {
  const SheetViewBarComponent({
    super.key,
    required this.state,
    required this.onNoteNames,
    required this.onNaming,
    required this.onFollow,
    required this.onHorizontal,
    required this.onWidth,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onResetZoom,
  });

  final SheetViewStoreState state;
  final ValueChanged<bool> onNoteNames;
  final ValueChanged<NoteNamingEnum> onNaming;
  final ValueChanged<bool> onFollow;
  final ValueChanged<bool> onHorizontal;
  final ValueChanged<SheetWidthEnum> onWidth;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onResetZoom;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
            label: Text(l10n.note_names),
            tooltip: l10n.write_each_notes_name_above_its_staff,
            selected: state.noteNames,
            onSelected: onNoteNames,
          ),
          if (state.noteNames)
            SegmentedButton<NoteNamingEnum>(
              key: const ValueKey('note-naming'),
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                ButtonSegment(
                  value: NoteNamingEnum.letters,
                  label: Text(l10n.c_d_e),
                ),
                ButtonSegment(
                  value: NoteNamingEnum.solfege,
                  label: Text(l10n.do_re_mi),
                ),
              ],
              selected: {state.naming},
              onSelectionChanged: (s) => onNaming(s.first),
            ),
          Tooltip(
            message: l10n.while_playing_scroll_to_keep_the_cursor_in_view,
            child: Row(
              mainAxisSize: .min,
              spacing: 4,
              children: [
                Text(l10n.follow),
                Switch(
                  key: const ValueKey('follow'),
                  value: state.follow,
                  onChanged: onFollow,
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
                tooltip: l10n.pages,
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.view_week_outlined),
                tooltip: l10n.one_line_scrolling_sideways,
              ),
            ],
            selected: {state.horizontal},
            onSelectionChanged: (s) => onHorizontal(s.first),
          ),
          if (!state.horizontal)
            SegmentedButton<SheetWidthEnum>(
              key: const ValueKey('sheet-width'),
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                ButtonSegment(
                  value: SheetWidthEnum.normal,
                  icon: const Icon(Icons.crop_portrait),
                  tooltip: l10n.normal_width,
                ),
                ButtonSegment(
                  value: SheetWidthEnum.wide,
                  icon: const Icon(Icons.crop_landscape),
                  tooltip: l10n.wide,
                ),
                ButtonSegment(
                  value: SheetWidthEnum.full,
                  icon: const Icon(Icons.fit_screen_outlined),
                  tooltip: l10n.full_width,
                ),
              ],
              selected: {state.width},
              onSelectionChanged: (s) => onWidth(s.first),
            ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: l10n.zoom_out,
            onPressed: state.canZoomOut ? onZoomOut : null,
            icon: const Icon(Icons.zoom_out),
          ),
          TextButton(
            onPressed: onResetZoom,
            child: Text('${(state.zoom * 100).round()}%'),
          ),
          IconButton(
            tooltip: l10n.zoom_in,
            onPressed: state.canZoomIn ? onZoomIn : null,
            icon: const Icon(Icons.zoom_in),
          ),
        ],
      ),
    );
  }
}

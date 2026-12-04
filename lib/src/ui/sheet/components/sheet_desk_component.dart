import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../player/controllers/player_store.dart';
import '../controllers/sheet_view_store.dart';
import 'score/score_colors.dart';
import 'score/score_view_component.dart';

class SheetDeskComponent extends StatelessWidget {
  const SheetDeskComponent({
    super.key,
    required this.sheet,
    required this.view,
    required this.player,
    required this.onSeek,
  });

  // Pixels between staff lines at 100%: big enough for crisp heads and
  // symbols on a 1x screen.
  static const baseStaffSpace = 10.0;

  final SheetEntity sheet;
  final SheetViewStoreState view;
  final PlayerStore player;
  final ValueChanged<Duration> onSeek;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dark = sheetScheme(context.colorScheme);
    final clip = sheet.clip;
    final ink = ScoreColors.of(context.colorScheme, const []).ink;
    final small = context.textTheme.bodySmall?.copyWith(
      color: dark.onSurfaceVariant,
    );
    return ColoredBox(
      key: const ValueKey('sheet-desk'),
      color: sheetDesk,
      child: ListView(
        padding: const .fromLTRB(32, 24, 32, 40),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: view.horizontal
                    ? double.infinity
                    : view.width.maxWidth,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: sheetPaper,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: dark.outlineVariant),
                ),
                child: Padding(
                  padding: const .fromLTRB(16, 32, 24, 32),
                  child: Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      Text(
                        sheet.title,
                        key: const ValueKey('sheet-title'),
                        textAlign: TextAlign.center,
                        style: context.textTheme.headlineMedium?.copyWith(
                          color: ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (sheet.name.isNotEmpty)
                        Padding(
                          padding: const .only(top: 4),
                          child: Text(
                            sheet.name,
                            textAlign: TextAlign.center,
                            style: context.textTheme.titleMedium?.copyWith(
                              color: dark.onSurfaceVariant,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            l10n.quarter_note_equals_x(
                              sheet.timing.bpm.round(),
                            ),
                            style: small,
                          ),
                          const Spacer(),
                          if (clip != null)
                            Text(
                              l10n.x_y_z(
                                clip.start.clipTime,
                                clip.end.clipTime,
                                clip.length.clipTime,
                              ),
                              style: small,
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ScoreViewComponent(
                        score: sheet.score,
                        timing: sheet.timing,
                        player: player,
                        onSeek: onSeek,
                        hiddenParts: view.hiddenOnSheet,
                        noteNames: view.noteNames
                            ? switch (view.naming) {
                                NoteNaming.letters => l10n.c_d_e_f_g_a_b,
                                NoteNaming.solfege =>
                                  l10n.do_re_mi_fa_sol_la_si,
                              }.split(',')
                            : null,
                        staffSpace: baseStaffSpace * view.zoom,
                        horizontal: view.horizontal,
                        follow: view.follow,
                        background: sheetPaper,
                        partOrder: [for (final p in sheet.parts) p.id],
                        allHiddenText: l10n.every_part_is_muted_in_the_mixer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

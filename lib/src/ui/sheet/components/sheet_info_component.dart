import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/separation_mode_extensions.dart';
import '../../app/extensions/transcription_engine_extensions.dart';

class SheetInfoComponent extends StatelessWidget {
  const SheetInfoComponent({
    super.key,
    required this.sheet,
    required this.onOpenExternally,
  });

  final SheetEntity sheet;

  final ValueChanged<String> onOpenExternally;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final timing = sheet.timing;
    final clip = sheet.clip;

    return Column(
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        Text(
          [
            sheet.engine.label(context),
            sheet.separation.shortLabel(context),
            if (clip != null)
              l10n.part_x_y(
                clip.start.clipTime,
                clip.end.clipTime,
              ),
          ].join(', '),
        ),
        if (sheet.detected.isNotEmpty)
          Text(
            l10n.found_x(
              [
                for (final instrument in sheet.detected)
                  instrument.share > 0
                      ? '${instrument.name} ${(instrument.share * 100).round()}%'
                      : instrument.name,
              ].join(', '),
            ),
          ),
        Text(
          l10n.about_x_bpm_y_4_z(
                timing.bpm.toStringAsFixed(1),
                timing.beatsPerBar,
                sheet.key,
              ) +
              (timing.steady ? '' : ' (${l10n.tempo_varies})'),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: .center,
          children: [
            ActionChip(
              avatar: const Icon(Icons.music_note, size: 18),
              label: Text(l10n.midi),
              onPressed: () => onOpenExternally(sheet.midiUrl),
            ),
            ActionChip(
              avatar: const Icon(Icons.description_outlined, size: 18),
              label: Text(l10n.musicxml),
              tooltip: l10n.open_in_musescore,
              onPressed: () => onOpenExternally(sheet.musicXmlUrl),
            ),

            for (final skipped in sheet.skipped)
              ActionChip(
                avatar: const Icon(Icons.block, size: 18),
                label: Text(l10n.x_skipped_y(skipped.name, skipped.reason)),
                tooltip: skipped.originalUrl != null
                    ? l10n.listen_anyway
                    : null,
                onPressed: switch (skipped.originalUrl) {
                  final url? => () => onOpenExternally(url),
                  null => null,
                },
              ),
          ],
        ),
        Text(
          l10n.click_anywhere_on_the_sheet_to_play,
          style: context.textTheme.bodySmall,
        ),
      ],
    );
  }
}

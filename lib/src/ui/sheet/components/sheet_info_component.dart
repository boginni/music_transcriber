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
    return Column(
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        Text(
          [
            sheet.engine.label(context),
            sheet.separation.shortLabel(context),
            if (sheet.clip case final clip?)
              l10n.clip_of(
                clip.start.clipTime,
                clip.end.clipTime,
              ),
          ].join(', '),
        ),
        if (sheet.detected.isNotEmpty)
          Text(
            l10n.detected_instruments(
              [
                for (final d in sheet.detected)
                  d.share > 0
                      ? '${d.name} ${(d.share * 100).round()}%'
                      : d.name,
              ].join(', '),
            ),
          ),
        Text(
          l10n.sheet_summary(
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
              label: Text(l10n.open_midi),
              onPressed: () => onOpenExternally(sheet.midiUrl),
            ),
            ActionChip(
              avatar: const Icon(Icons.description_outlined, size: 18),
              label: Text(l10n.open_musicxml),
              tooltip: l10n.open_musicxml_tooltip,
              onPressed: () => onOpenExternally(sheet.musicXmlUrl),
            ),
            for (final s in sheet.skipped)
              ActionChip(
                avatar: const Icon(Icons.block, size: 18),
                label: Text(l10n.skipped_part(s.name, s.reason)),
                tooltip: s.originalUrl != null ? l10n.listen_anyway : null,
                onPressed: switch (s.originalUrl) {
                  final url? => () => onOpenExternally(url),
                  null => null,
                },
              ),
          ],
        ),
        Text(l10n.seek_tip, style: context.textTheme.bodySmall),
      ],
    );
  }
}

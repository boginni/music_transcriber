import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';

extension TaskProgressL10n on TaskProgressEntity {
  /// "Isolating Piano", "Finding the beat"...
  String label(BuildContext context) {
    final l10n = context.l10n;
    final name = partName;
    return switch (stage) {
      TaskStage.decode => l10n.stage_decode,
      TaskStage.beats => l10n.stage_beats,
      TaskStage.detect => l10n.stage_detect,
      TaskStage.isolate => l10n.stage_isolate(name ?? ''),
      TaskStage.verify => l10n.stage_verify(name ?? ''),
      TaskStage.separate => l10n.stage_separate,
      TaskStage.transcribe =>
        name == null ? l10n.stage_transcribe_all : l10n.stage_transcribe(name),
      TaskStage.sheet => l10n.stage_sheet,
      TaskStage.unknown => l10n.stage_working,
    };
  }
}

/// 4:07, 1:02:30.
String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

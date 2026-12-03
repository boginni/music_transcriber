import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';

extension TaskProgressL10n on TaskProgressEntity {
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

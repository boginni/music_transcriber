import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../../domain/dto/entities/transcription/task_stage_enum.dart';

extension TaskProgressL10n on TaskProgressEntity {
  String label(BuildContext context) {
    final l10n = context.l10n;
    final name = partName;

    return switch (stage) {
      TaskStageEnum.decode => l10n.reading_the_recording,
      TaskStageEnum.beats => l10n.finding_the_beat,
      TaskStageEnum.detect => l10n.finding_the_instruments,
      TaskStageEnum.isolate => l10n.isolating_x(name ?? ''),
      TaskStageEnum.verify => l10n.checking_the_x_cut(name ?? ''),
      TaskStageEnum.separate => l10n.separating_stems,
      TaskStageEnum.transcribe =>
        name == null ? l10n.transcribing : l10n.transcribing_x(name),
      TaskStageEnum.sheet => l10n.writing_the_sheet,
      TaskStageEnum.unknown => l10n.working,
    };
  }
}

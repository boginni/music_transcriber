import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';

extension TaskProgressL10n on TaskProgressEntity {
  String label(BuildContext context) {
    final l10n = context.l10n;
    final name = partName;
    return switch (stage) {
      TaskStage.decode => l10n.reading_the_recording,
      TaskStage.beats => l10n.finding_the_beat,
      TaskStage.detect => l10n.finding_the_instruments,
      TaskStage.isolate => l10n.isolating_x(name ?? ''),
      TaskStage.verify => l10n.checking_the_x_cut(name ?? ''),
      TaskStage.separate => l10n.separating_stems,
      TaskStage.transcribe =>
        name == null ? l10n.transcribing : l10n.transcribing_x(name),
      TaskStage.sheet => l10n.writing_the_sheet,
      TaskStage.unknown => l10n.working,
    };
  }
}

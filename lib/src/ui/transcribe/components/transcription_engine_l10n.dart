import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/transcription_engine.dart';

extension TranscriptionEngineL10n on TranscriptionEngine {
  String label(BuildContext context) => switch (this) {
    TranscriptionEngine.muscriptor => context.l10n.engine_muscriptor,
    TranscriptionEngine.piano => context.l10n.engine_piano,
    TranscriptionEngine.yourmt3 => context.l10n.engine_yourmt3,
  };

  String shortLabel(BuildContext context) => switch (this) {
    TranscriptionEngine.muscriptor => context.l10n.engine_muscriptor_short,
    TranscriptionEngine.piano => context.l10n.engine_piano_short,
    TranscriptionEngine.yourmt3 => context.l10n.engine_yourmt3_short,
  };
}

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';

extension TranscriptionEngineL10n on TranscriptionEngine {
  String label(BuildContext context) => switch (this) {
    TranscriptionEngine.muscriptor => context.l10n.muscriptor_any_instruments,
    TranscriptionEngine.piano => context.l10n.piano_model_piano_only,
  };

  String transcriberName(BuildContext context, MuscriptorSize? size) =>
      switch (this) {
        TranscriptionEngine.piano => context.l10n.piano_model,
        TranscriptionEngine.muscriptor => context.l10n.muscriptor_x(
          (size ?? MuscriptorSize.large).name,
        ),
      };
}

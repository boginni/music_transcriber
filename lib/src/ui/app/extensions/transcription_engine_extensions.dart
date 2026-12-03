import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';

extension TranscriptionEngineL10n on TranscriptionEngine {
  String label(BuildContext context) => switch (this) {
    TranscriptionEngine.muscriptor => context.l10n.engine_muscriptor,
    TranscriptionEngine.piano => context.l10n.engine_piano,
  };

  String transcriberName(BuildContext context, MuscriptorSize? size) =>
      switch (this) {
        TranscriptionEngine.piano => context.l10n.transcriber_piano,
        TranscriptionEngine.muscriptor => context.l10n.transcriber_muscriptor(
          (size ?? MuscriptorSize.large).name,
        ),
      };
}

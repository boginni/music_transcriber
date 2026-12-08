import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/muscriptor_size_enum.dart';
import '../../../domain/dto/entities/transcription/transcription_engine_enum.dart';

extension TranscriptionEngineL10n on TranscriptionEngineEnum {
  String label(BuildContext context) => switch (this) {
    TranscriptionEngineEnum.muscriptor =>
      context.l10n.muscriptor_any_instruments,
    TranscriptionEngineEnum.piano => context.l10n.piano_model_piano_only,
  };

  String transcriberName(BuildContext context, MuscriptorSizeEnum? size) =>
      switch (this) {
        TranscriptionEngineEnum.piano => context.l10n.piano_model,
        TranscriptionEngineEnum.muscriptor => context.l10n.muscriptor_x(
          (size ?? MuscriptorSizeEnum.large).name,
        ),
      };
}

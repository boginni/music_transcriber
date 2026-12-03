import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/model_size.dart';

extension ModelSizeL10n on ModelSize {
  String detectorName(BuildContext context) => switch (this) {
    ModelSize.large => context.l10n.pe_a_frame_large,
    ModelSize.base => context.l10n.pe_a_frame_base,
    ModelSize.small => context.l10n.pe_a_frame_small,
  };

  String isolatorName(BuildContext context) => switch (this) {
    ModelSize.large => context.l10n.sam_audio_large,
    ModelSize.base => context.l10n.sam_audio_base,
    ModelSize.small => context.l10n.sam_audio_small,
  };
}

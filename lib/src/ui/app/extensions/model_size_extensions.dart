import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/model_size_enum.dart';

extension ModelSizeL10n on ModelSizeEnum {
  String detectorName(BuildContext context) => switch (this) {
    ModelSizeEnum.large => context.l10n.pe_a_frame_large,
    ModelSizeEnum.base => context.l10n.pe_a_frame_base,
    ModelSizeEnum.small => context.l10n.pe_a_frame_small,
  };

  String isolatorName(BuildContext context) => switch (this) {
    ModelSizeEnum.large => context.l10n.sam_audio_large,
    ModelSizeEnum.base => context.l10n.sam_audio_base,
    ModelSizeEnum.small => context.l10n.sam_audio_small,
  };
}

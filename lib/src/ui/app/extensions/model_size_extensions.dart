import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/model_size.dart';

extension ModelSizeL10n on ModelSize {
  String detectorName(BuildContext context) => switch (this) {
    ModelSize.large => context.l10n.detector_large,
    ModelSize.base => context.l10n.detector_base,
    ModelSize.small => context.l10n.detector_small,
  };

  String isolatorName(BuildContext context) => switch (this) {
    ModelSize.large => context.l10n.isolator_large,
    ModelSize.base => context.l10n.isolator_base,
    ModelSize.small => context.l10n.isolator_small,
  };
}

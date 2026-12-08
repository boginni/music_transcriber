import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/label_mode_enum.dart';

extension LabelModeL10n on LabelModeEnum {
  String label(BuildContext context) => switch (this) {
    LabelModeEnum.all => context.l10n.all_chosen_instruments,
    LabelModeEnum.own => context.l10n.only_itself,
    LabelModeEnum.none => context.l10n.no_labels,
  };
}

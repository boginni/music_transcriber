import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/label_mode.dart';

extension LabelModeL10n on LabelMode {
  String label(BuildContext context) => switch (this) {
    LabelMode.all => context.l10n.all_chosen_instruments,
    LabelMode.own => context.l10n.only_itself,
    LabelMode.none => context.l10n.no_labels,
  };
}

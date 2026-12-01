import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/separation_mode.dart';

extension SeparationModeL10n on SeparationMode {
  String label(BuildContext context) => switch (this) {
    SeparationMode.none => context.l10n.separation_none,
    SeparationMode.stems => context.l10n.separation_stems,
    SeparationMode.instruments => context.l10n.separation_instruments,
  };

  String shortLabel(BuildContext context) => switch (this) {
    SeparationMode.none => context.l10n.mode_raw,
    SeparationMode.stems => context.l10n.mode_stems,
    SeparationMode.instruments => context.l10n.mode_instruments,
  };
}

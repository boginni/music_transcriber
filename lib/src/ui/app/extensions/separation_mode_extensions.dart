import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';

extension SeparationModeL10n on SeparationModeEnum {
  String label(BuildContext context) => switch (this) {
    SeparationModeEnum.none => context.l10n.raw_recording,
    SeparationModeEnum.stems => context.l10n.demucs_stems,
    SeparationModeEnum.instruments => context.l10n.each_instrument_isolated,
  };

  String shortLabel(BuildContext context) => switch (this) {
    SeparationModeEnum.none => context.l10n.raw,
    SeparationModeEnum.stems => context.l10n.stems,
    SeparationModeEnum.instruments => context.l10n.isolated,
  };
}

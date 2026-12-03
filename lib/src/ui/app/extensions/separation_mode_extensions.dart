import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/separation_mode.dart';

extension SeparationModeL10n on SeparationMode {
  String label(BuildContext context) => switch (this) {
    SeparationMode.none => context.l10n.raw_recording,
    SeparationMode.stems => context.l10n.demucs_stems,
    SeparationMode.instruments => context.l10n.each_instrument_isolated,
  };

  String shortLabel(BuildContext context) => switch (this) {
    SeparationMode.none => context.l10n.raw,
    SeparationMode.stems => context.l10n.stems,
    SeparationMode.instruments => context.l10n.isolated,
  };
}

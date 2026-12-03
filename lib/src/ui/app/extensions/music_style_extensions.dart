import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';

extension MusicStyleL10n on MusicStyle {
  String label(BuildContext context) => switch (this) {
    MusicStyle.electronic => context.l10n.style_electronic,
    MusicStyle.rockPop => context.l10n.style_rock_pop,
    MusicStyle.jazz => context.l10n.style_jazz,
    MusicStyle.orchestral => context.l10n.style_orchestral,
    MusicStyle.soloPiano => context.l10n.style_solo_piano,
  };
}

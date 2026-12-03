import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';

extension MusicStyleL10n on MusicStyle {
  String label(BuildContext context) => switch (this) {
    MusicStyle.electronic => context.l10n.electronic_music,
    MusicStyle.rockPop => context.l10n.pop_rock,
    MusicStyle.jazz => context.l10n.jazz,
    MusicStyle.orchestral => context.l10n.orchestral_music,
    MusicStyle.soloPiano => context.l10n.solo_piano,
  };
}

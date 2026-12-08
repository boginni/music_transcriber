import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/music_style_enum.dart';

extension MusicStyleL10n on MusicStyleEnum {
  String label(BuildContext context) => switch (this) {
    MusicStyleEnum.electronic => context.l10n.electronic_music,
    MusicStyleEnum.rockPop => context.l10n.pop_rock,
    MusicStyleEnum.jazz => context.l10n.jazz,
    MusicStyleEnum.orchestral => context.l10n.orchestral_music,
    MusicStyleEnum.soloPiano => context.l10n.solo_piano,
  };
}

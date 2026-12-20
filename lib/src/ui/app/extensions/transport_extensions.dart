import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:media_playback_components/media_playback_components.dart';

import '../records/transport_jumps_record.dart';

extension TransportExtensions on BuildContext {
  TransportTextsEntity get transportTexts => TransportTextsEntity(
    play: l10n.x_space(l10n.play),
    pause: l10n.x_space(l10n.pause),
    stop: l10n.stop,
  );

  /// Returns [TransportJumpsRecord] jumps in seconds, for recordings without a beat grid.
  TransportJumpsRecord jumpsBySeconds(
    Duration jump,
    ValueChanged<Duration> onSkip,
  ) => TransportJumpsRecord(
    back: TransportJumpEntity(
      tooltip: l10n.back_x_s(jump.inSeconds),
      icon: Icons.replay_5,
      onPressed: () => onSkip(-jump),
    ),
    forward: TransportJumpEntity(
      tooltip: l10n.forward_x_s(jump.inSeconds),
      icon: Icons.forward_5,
      onPressed: () => onSkip(jump),
    ),
  );
}

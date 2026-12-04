import 'package:flutter/foundation.dart';

import '../entities/playback_frame_entity.dart';

class ScorePlaybackStore extends ChangeNotifier {
  PlaybackFrameEntity _frame = PlaybackFrameEntity.none;

  PlaybackFrameEntity get frame => _frame;

  set frame(PlaybackFrameEntity value) {
    _frame = value;
    notifyListeners();
  }

  // The line last scrolled to while following; -1 for none yet. Nothing
  // draws it, so changing it tells no one.
  int followed = -1;
}

import 'package:flutter/foundation.dart';

// Where the music is, for the sheet to draw and follow. An audio player is
// one; anything else that moves through the score can be too.
abstract interface class ScorePlayhead implements Listenable {
  // The time being heard now, in seconds on the score's timing.
  double get seconds;

  bool get playing;

  // 1 is the written tempo.
  double get speed;
}

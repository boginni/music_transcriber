import 'package:flutter/foundation.dart';
import 'package:sheet_music/sheet_music.dart';

class FakePlayhead extends ChangeNotifier implements ScorePlayhead {
  FakePlayhead({this.seconds = 0, this.playing = false, this.speed = 1});

  @override
  double seconds;

  @override
  bool playing;

  @override
  double speed;

  void moveTo(double to, {bool playing = true}) {
    seconds = to;
    this.playing = playing;
    notifyListeners();
  }
}

import 'dart:typed_data';

class PlaybackParamsEntity {
  final int fromFrame;
  final int Function() endFrame;
  final Int16List Function(int from, int to) render;
  final void Function(int frame) onFrame;
  final void Function() onEnd;

  const PlaybackParamsEntity({
    required this.fromFrame,
    required this.endFrame,
    required this.render,
    required this.onFrame,
    required this.onEnd,
  });
}

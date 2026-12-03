import 'dart:math' as math;
import 'dart:typed_data';

import 'mix_track.dart';

Int16List mixFrames(
  List<MixTrack> tracks,
  int from,
  int to, {
  required double master,
  double speed = 1,
}) {
  final out = Float32List((to - from) * 2);
  for (final t in tracks) {
    final pcm = t.activePcmAt(speed);
    if (pcm == null || t.volume == 0) {
      continue;
    }
    final gain = t.volume * master;
    final end = math.min(to * 2, pcm.length);
    for (var i = from * 2; i < end; i++) {
      out[i - from * 2] += pcm[i] * gain;
    }
  }
  final mixed = Int16List(out.length);
  for (var i = 0; i < out.length; i++) {
    mixed[i] = out[i].round().clamp(-32768, 32767);
  }
  return mixed;
}

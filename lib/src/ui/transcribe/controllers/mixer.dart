import 'dart:math' as math;
import 'dart:typed_data';

import 'player_store.dart';

/// Frames [from, to) of [tracks] mixed down: each track's selected source
/// at its volume, times [master], clipped to 16 bits. Interleaved stereo.
Int16List mixFrames(
  List<MixTrack> tracks,
  int from,
  int to, {
  required double master,
}) {
  final out = Float32List((to - from) * 2);
  for (final t in tracks) {
    final pcm = t.activePcm;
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

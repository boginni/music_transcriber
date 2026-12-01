import 'dart:typed_data';

import 'package:music_transcriber/src/ui/transcribe/controllers/mixer.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/player_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'given tracks with volumes '
    'when mixing '
    'then active sources are summed with gains, off ones skipped, and clipped',
    () {
      final a = MixTrack(id: 'a', name: 'A')
        ..volume = 1
        ..pcm[TrackSource.synth] = Int16List.fromList([
          1000,
          1000,
          30000,
          30000,
        ]);
      final b = MixTrack(id: 'b', name: 'B')
        ..volume = 0.5
        ..pcm[TrackSource.synth] = Int16List.fromList([
          2000,
          -2000,
          30000,
          30000,
        ]);
      final off = MixTrack(id: 'c', name: 'C', source: TrackSource.off)
        ..pcm[TrackSource.original] = Int16List.fromList([9, 9, 9, 9]);
      final tracks = [a, b, off];

      expect(mixFrames(tracks, 0, 2, master: 1), [2000, 0, 32767, 32767]);
      // Past a track's end it is just silence from that track.
      expect(mixFrames(tracks, 1, 3, master: 1), [32767, 32767, 0, 0]);
    },
  );

  test('player store length is the longest loaded source', () {
    final store = PlayerStore()
      ..tracks = [
        MixTrack(id: 'a', name: 'A')..pcm[TrackSource.synth] = Int16List(10),
        MixTrack(id: 'b', name: 'B')
          ..pcm[TrackSource.original] = Int16List(44100 * 2),
      ];
    expect(store.lengthFrames, 44100);
    expect(store.length, const Duration(seconds: 1));
  });
}

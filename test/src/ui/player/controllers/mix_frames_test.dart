import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/ui/player/controllers/mix_frames.dart';
import 'package:music_transcriber/src/ui/player/controllers/mix_track.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_store.dart';

void main() {
  test(
    'given tracks with volumes '
    'when mixing '
    'then active sources are summed with gains, off ones skipped, and clipped',
    () {
      final a = const MixTrack(id: 'a', name: 'A', volume: 1).withPcm(
        TrackSource.synth,
        Int16List.fromList([1000, 1000, 30000, 30000]),
      );
      final b = const MixTrack(id: 'b', name: 'B', volume: 0.5).withPcm(
        TrackSource.synth,
        Int16List.fromList([2000, -2000, 30000, 30000]),
      );
      final off = const MixTrack(
        id: 'c',
        name: 'C',
        source: TrackSource.off,
      ).withPcm(TrackSource.original, Int16List.fromList([9, 9, 9, 9]));
      final tracks = [a, b, off];

      expect(mixFrames(tracks, 0, 2, master: 1), [2000, 0, 32767, 32767]);
      expect(mixFrames(tracks, 1, 3, master: 1), [32767, 32767, 0, 0]);
    },
  );

  test(
    'given loaded sources '
    'when the length is read '
    'then it is the longest one',
    () {
      final state = PlayerStoreState.loaded(
        tracks: [
          const MixTrack(
            id: 'a',
            name: 'A',
          ).withPcm(TrackSource.synth, Int16List(10)),
          const MixTrack(
            id: 'b',
            name: 'B',
            source: TrackSource.original,
          ).withPcm(TrackSource.original, Int16List(44100 * 2)),
        ],
      );
      expect(state.lengthFrames, 44100);
      expect(state.length, const Duration(seconds: 1));
    },
  );
}

import 'package:music_synth/music_synth.dart';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_store.dart';

void main() {
  test(
    'given loaded sources '
    'when the length is read '
    'then it is the longest one',
    () {
      final state = PlayerStoreState.success(
        tracks: [
          const MixTrackEntity(
            id: 'a',
            name: 'A',
          ).withPcm(TrackSourceEnum.synth, Int16List(10)),
          const MixTrackEntity(
            id: 'b',
            name: 'B',
            source: TrackSourceEnum.original,
          ).withPcm(TrackSourceEnum.original, Int16List(44100 * 2)),
        ],
      );
      expect(state.lengthFrames, 44100);
      expect(state.length, const Duration(seconds: 1));
    },
  );
}

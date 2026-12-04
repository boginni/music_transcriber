import 'dart:typed_data';

import 'package:music_transcriber/src/external/audio/wavetable_drums.dart';
import 'package:music_transcriber/src/external/audio/wavetable_synth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('renders notes where they are, silence elsewhere', () {
    final pcm = synthesize(Float64List.fromList([1.0, 1.5, 69]), 0);
    final frames = pcm.length ~/ 2;
    expect(frames, greaterThan(1.5 * sampleRate));
    int peak(double from, double to) {
      var m = 0;
      for (
        var i = (from * sampleRate).round();
        i < (to * sampleRate).round();
        i++
      ) {
        m = m < pcm[i * 2].abs() ? pcm[i * 2].abs() : m;
      }
      return m;
    }

    expect(peak(0, 0.99), 0);
    expect(peak(1.0, 1.5), greaterThan(1000));
    expect(pcm[2000], pcm[2001]); // stereo copy
  });

  test('every offered instrument renders, unknown programs fall back', () {
    final notes = Float64List.fromList([0, 0.3, 40, 0, 0.3, 84]);
    for (final p in [...instruments.keys, 127]) {
      final pcm = synthesize(notes, p);
      expect(pcm.any((s) => s != 0), isTrue, reason: 'program $p');
    }
  });

  test('a song-length part renders quickly', () {
    final notes = <double>[];
    for (var i = 0; i < 3000; i++) {
      final t = i * 0.08;
      notes.addAll([t, t + 0.5, 40.0 + i % 40]);
    }
    final sw = Stopwatch()..start();
    synthesize(Float64List.fromList(notes), 48);
    expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test(
    'given drum hits '
    'when the simple kit plays them '
    'then each hit sounds and the kit is quiet between them',
    () {
      final pcm = synthesizeDrums(
        Float64List.fromList([0.0, 0.2, 36, 1.0, 1.2, 38, 2.0, 2.2, 42]),
      );
      int peak(double from, double to) {
        var m = 0;
        for (
          var i = (from * sampleRate).round();
          i < (to * sampleRate).round();
          i++
        ) {
          m = m < pcm[i * 2].abs() ? pcm[i * 2].abs() : m;
        }
        return m;
      }

      expect(peak(0, 0.1), greaterThan(3000));
      expect(peak(1.0, 1.1), greaterThan(3000));
      expect(peak(2.0, 2.05), greaterThan(1000));
      expect(peak(0.6, 0.95), lessThan(200));
    },
  );
}

import 'dart:typed_data';

import 'package:app_template/src/ui/transcribe/mix_player.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _wav(List<int> samples, {int channels = 2}) {
  final dataLen = samples.length * 2;
  final b = ByteData(44 + dataLen);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  b.setUint32(4, 36 + dataLen, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  b
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, channels, Endian.little)
    ..setUint32(24, 44100, Endian.little)
    ..setUint32(28, 44100 * channels * 2, Endian.little)
    ..setUint16(32, channels * 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  tag(36, 'data');
  b.setUint32(40, dataLen, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    b.setInt16(44 + i * 2, samples[i], Endian.little);
  }
  return b.buffer.asUint8List();
}

void main() {
  test('parseWav reads stereo and upmixes mono', () {
    expect(parseWav(_wav([1, -2, 3, -4])), [1, -2, 3, -4]);
    expect(parseWav(_wav([5, -6], channels: 1)), [5, 5, -6, -6]);
  });

  test('mixRange sums active tracks with gains, skips off, and clips', () {
    final a = MixTrack(id: 'a', name: 'A', originalUrl: '', synthUrl: '')
      ..volume = 1
      ..pcm[TrackSource.synth] = Int16List.fromList([1000, 1000, 30000, 30000]);
    final b = MixTrack(id: 'b', name: 'B', originalUrl: '', synthUrl: '')
      ..volume = 0.5
      ..pcm[TrackSource.synth] = Int16List.fromList([2000, -2000, 30000, 30000]);
    final off = MixTrack(
      id: 'c', name: 'C', originalUrl: '', source: TrackSource.off,
    )..pcm[TrackSource.original] = Int16List.fromList([9, 9, 9, 9]);

    final player = MixPlayer(Dio(), [a, b, off])..master = 1;
    expect(player.lengthFrames, 2);
    expect(player.mixRange(0, 2), [2000, 0, 32767, 32767]);
    // Ranges past a track's end are just silence from that track.
    expect(player.mixRange(1, 3), [32767, 32767, 0, 0]);
  });
}

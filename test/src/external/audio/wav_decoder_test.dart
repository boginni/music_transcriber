import 'dart:typed_data';

import 'package:music_transcriber/src/external/audio/wav_decoder.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _wav(List<int> samples, {int channels = 2, int rate = 44100}) {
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
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * channels * 2, Endian.little)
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
  test('reads stereo and upmixes mono', () {
    expect(decodeWav(_wav([1, -2, 3, -4])), [1, -2, 3, -4]);
    expect(decodeWav(_wav([5, -6], channels: 1)), [5, 5, -6, -6]);
  });

  test('rejects other formats', () {
    expect(() => decodeWav(Uint8List(4)), throwsFormatException);
    expect(
      () => decodeWav(_wav([1, 2], rate: 48000)),
      throwsFormatException,
    );
  });
}

import 'dart:math' as math;
import 'dart:typed_data';

/// Minimal WAV reader for what the server produces: PCM 16-bit at
/// [expectedRate]. Returns interleaved stereo; mono is duplicated.
Int16List decodeWav(Uint8List bytes, {int expectedRate = 44100}) {
  final data = ByteData.sublistView(bytes);
  String tag(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
  if (bytes.length < 12 || tag(0) != 'RIFF' || tag(8) != 'WAVE') {
    throw const FormatException('not a WAV file');
  }
  var channels = 2;
  var pos = 12;
  while (pos + 8 <= bytes.length) {
    final id = tag(pos);
    final size = data.getUint32(pos + 4, Endian.little);
    final body = pos + 8;
    if (id == 'fmt ') {
      channels = data.getUint16(body + 2, Endian.little);
      final rate = data.getUint32(body + 4, Endian.little);
      final bits = data.getUint16(body + 14, Endian.little);
      if (rate != expectedRate || bits != 16) {
        throw FormatException(
          'expected $expectedRate Hz 16-bit, got $rate/$bits',
        );
      }
    } else if (id == 'data') {
      final n = math.min(size, bytes.length - body) ~/ 2;
      final start = bytes.offsetInBytes + body;
      // Fast path: view the bytes directly (needs 2-byte alignment; WAV is
      // little-endian like x86 and ARM).
      final samples = start.isEven
          ? bytes.buffer.asInt16List(start, n)
          : Int16List.fromList([
              for (var i = 0; i < n; i++)
                data.getInt16(body + i * 2, Endian.little),
            ]);
      if (channels == 2) {
        return samples;
      }
      final stereo = Int16List(n * 2);
      for (var i = 0; i < n; i++) {
        stereo[i * 2] = samples[i];
        stereo[i * 2 + 1] = samples[i];
      }
      return stereo;
    }
    pos = body + size + (size.isOdd ? 1 : 0);
  }
  throw const FormatException('WAV has no data chunk');
}

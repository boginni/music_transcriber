import 'dart:math' as math;
import 'dart:typed_data';

/// Decodes the server's WAV [bytes], 16-bit PCM at [expectedRate], into stereo.
///
/// QUIRK: a minimal reader; mono is duplicated into both channels.
Int16List decodeWav(Uint8List bytes, {int expectedRate = 44100}) {
  final byteData = ByteData.sublistView(bytes);

  String tag(int offset) =>
      String.fromCharCodes(bytes.sublist(offset, offset + 4));

  final isWav = bytes.length >= 12 && tag(0) == 'RIFF' && tag(8) == 'WAVE';

  if (isWav == false) {
    throw const FormatException('not a WAV file');
  }

  var channels = 2;
  var pos = 12;

  while (pos + 8 <= bytes.length) {
    final id = tag(pos);
    final size = byteData.getUint32(pos + 4, Endian.little);
    final body = pos + 8;

    if (id == 'fmt ') {
      channels = byteData.getUint16(body + 2, Endian.little);
      final rate = byteData.getUint32(body + 4, Endian.little);
      final bits = byteData.getUint16(body + 14, Endian.little);

      if (rate != expectedRate || bits != 16) {
        throw FormatException(
          'expected $expectedRate Hz 16-bit, got $rate/$bits',
        );
      }
    } else if (id == 'data') {
      final frames = math.min(size, bytes.length - body) ~/ 2;
      final start = bytes.offsetInBytes + body;
      final samples = _canViewSamplesAt(start)
          ? bytes.buffer.asInt16List(start, frames)
          : Int16List.fromList([
              for (var i = 0; i < frames; i++)
                byteData.getInt16(body + i * 2, Endian.little),
            ]);

      if (channels == 2) {
        return samples;
      }

      final stereo = Int16List(frames * 2);

      for (var i = 0; i < frames; i++) {
        stereo[i * 2] = samples[i];
        stereo[i * 2 + 1] = samples[i];
      }

      return stereo;
    }

    pos = body + size + (size.isOdd ? 1 : 0);
  }

  throw const FormatException('WAV has no data chunk');
}

/// Tells whether samples can be viewed in place at [offset].
///
/// QUIRK: WAV is little-endian, like x86 and ARM, so the bytes are already the
/// samples; only the 2-byte alignment can be wrong.
bool _canViewSamplesAt(int offset) => offset.isEven;

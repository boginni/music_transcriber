import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/repositories/audio_repository.dart';

abstract interface class AudioSink {
  Duration get latency;

  void write(Int16List pcm);

  void close();
}

// PipeWire's pw-play: no native Flutter audio plugin is needed on Linux.
class AudioOutputDatasource {
  const AudioOutputDatasource();

  Future<AudioSink> open() async {
    final process = await Process.start('pw-play', [
      '--raw',
      '--rate',
      '${AudioRepository.sampleRate}',
      '--channels',
      '2',
      '--format',
      's16',
      '-',
    ]);
    unawaited(process.stdin.done.catchError((_) {}));
    return _PipeWireSink(process);
  }
}

class _PipeWireSink implements AudioSink {
  _PipeWireSink(this._process);

  final Process _process;

  // pw-play's default node latency.
  @override
  Duration get latency => const Duration(milliseconds: 100);

  @override
  void write(Int16List pcm) {
    _process.stdin.add(
      pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes),
    );
  }

  @override
  void close() => _process.kill();
}

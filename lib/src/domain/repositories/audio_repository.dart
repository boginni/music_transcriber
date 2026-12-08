import 'package:music_synth/music_synth.dart';
import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';

// All audio is interleaved stereo 16-bit PCM at sampleRate.
abstract interface class AudioRepository {
  static const sampleRate = PcmFormat.sampleRate;

  Future<Result<List<SynthInstrumentEntity>>> getInstruments(
    SynthSoundEnum sound,
  );

  Future<Result<Int16List>> loadRecording(String url);

  Future<Result<Int16List>> synthesize(SynthesizeParamsEntity params);

  // Streams render()'s frames to the speakers a little ahead of real time;
  // succeeds with the output latency.
  Future<Result<Duration>> play(PlaybackParamsEntity params);

  void stop();
}

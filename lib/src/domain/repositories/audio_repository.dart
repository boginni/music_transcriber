import 'package:music_synth/music_synth.dart';
import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';

/// The audio, all interleaved stereo 16-bit PCM at [pcmSampleRate].
abstract interface class AudioRepository {
  Future<Result<List<SynthInstrumentEntity>>> getInstruments(
    SynthSoundEnum sound,
  );

  Future<Result<Int16List>> loadRecording(String url);

  Future<Result<Int16List>> synthesize(SynthesizeParamsEntity params);

  /// Streams [PlaybackParamsEntity] frames to the speakers a little ahead of time.
  ///
  /// It succeeds with the output latency, as a [Duration].
  Future<Result<Duration>> play(PlaybackParamsEntity params);

  Future<Result<void>> stop();
}

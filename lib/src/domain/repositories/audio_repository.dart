import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/synth_instrument_entity.dart';
import '../dto/entities/transcription/synth_sound.dart';
import '../dto/params/playback_params_entity.dart';
import '../dto/params/transcription/transcription_params_entity.dart';

// All audio is interleaved stereo 16-bit PCM at sampleRate.
abstract interface class AudioRepository {
  static const sampleRate = 44100;

  Future<Result<List<SynthInstrumentEntity>>> getInstruments(SynthSound sound);

  Future<Result<Int16List>> loadRecording(String url);

  Future<Result<Int16List>> synthesize(SynthesizeParamsEntity params);

  // Streams render()'s frames to the speakers a little ahead of real time;
  // succeeds with the output latency.
  Future<Result<Duration>> play(PlaybackParamsEntity params);

  void stop();
}

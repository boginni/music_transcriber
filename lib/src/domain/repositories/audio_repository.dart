import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/synth_instrument_entity.dart';
import '../dto/params/transcription/transcription_params_entity.dart';

/// All audio is interleaved stereo 16-bit PCM at [AudioRepository.sampleRate].
abstract interface class AudioRepository {
  static const sampleRate = 44100;

  /// Instruments [synthesize] can play.
  List<SynthInstrumentEntity> get instruments;

  /// Downloads a recording (a WAV the server serves).
  Future<Result<Int16List>> loadRecording(String url);

  /// Plays notes with a synthesized instrument.
  Future<Result<Int16List>> synthesize(SynthesizeParamsEntity params);

  /// Opens the speakers.
  Future<Result<AudioSink>> openOutput();
}

/// Where played audio goes.
abstract interface class AudioSink {
  /// How long written audio takes to be heard.
  Duration get latency;

  void write(Int16List pcm);

  /// Stops right away, dropping whatever is still buffered.
  void close();
}

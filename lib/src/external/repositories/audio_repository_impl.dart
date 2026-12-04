import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/synth_instrument_entity.dart';
import '../../domain/dto/entities/transcription/synth_sound.dart';
import '../../domain/dto/params/playback_params_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../domain/repositories/audio_repository.dart';
import '../datasources/playback_datasource.dart';
import '../datasources/recording_datasource.dart';
import '../datasources/soundfont_datasource.dart';
import '../datasources/wavetable_synth_datasource.dart';

class AudioRepositoryImpl implements AudioRepository {
  final RecordingDatasource recordingDatasource;
  final SoundFontDatasource soundFontDatasource;
  final WavetableSynthDatasource wavetableSynthDatasource;
  final PlaybackDatasource playbackDatasource;

  const AudioRepositoryImpl(
    this.recordingDatasource,
    this.soundFontDatasource,
    this.wavetableSynthDatasource,
    this.playbackDatasource,
  );

  @override
  Future<Result<List<SynthInstrumentEntity>>> getInstruments(
    SynthSound sound,
  ) async {
    try {
      return Result.success(switch (sound) {
        SynthSound.soundFont => await soundFontDatasource.instruments(),
        SynthSound.simple => wavetableSynthDatasource.instruments(),
      });
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<Int16List>> loadRecording(String url) async {
    try {
      return Result.success(await recordingDatasource.load(url));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<Int16List>> synthesize(SynthesizeParamsEntity params) async {
    try {
      return Result.success(
        await switch (params.sound) {
          SynthSound.soundFont => soundFontDatasource.synthesize(params),
          SynthSound.simple => wavetableSynthDatasource.synthesize(params),
        },
      );
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<Duration>> play(PlaybackParamsEntity params) async {
    try {
      return Result.success(await playbackDatasource.play(params));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  void stop() => playbackDatasource.stop();
}

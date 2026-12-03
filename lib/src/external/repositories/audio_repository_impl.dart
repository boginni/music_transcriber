import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/synth_instrument_entity.dart';
import '../../domain/dto/params/playback_params_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../domain/repositories/audio_repository.dart';
import '../datasources/playback_datasource.dart';
import '../datasources/recording_datasource.dart';
import '../datasources/synth_datasource.dart';

class AudioRepositoryImpl implements AudioRepository {
  final RecordingDatasource recordingDatasource;
  final SynthDatasource synthDatasource;
  final PlaybackDatasource playbackDatasource;

  const AudioRepositoryImpl(
    this.recordingDatasource,
    this.synthDatasource,
    this.playbackDatasource,
  );

  @override
  List<SynthInstrumentEntity> get instruments => synthDatasource.instruments;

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
      return Result.success(await synthDatasource.synthesize(params));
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

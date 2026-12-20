import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:music_synth/music_synth.dart';

import '../../domain/repositories/audio_repository.dart';
import '../datasources/recording_datasource.dart';

class AudioRepositoryImpl implements AudioRepository {
  final RecordingDatasource recordingDatasource;
  final MusicSynth synth;
  final PcmPlayer player;

  const AudioRepositoryImpl(this.recordingDatasource, this.synth, this.player);

  @override
  Future<Result<List<SynthInstrumentEntity>>> getInstruments(
    SynthSoundEnum sound,
  ) async {
    try {
      return Result.success(await synth.instruments(sound));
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
      return Result.success(await synth.synthesize(params));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<Duration>> play(PlaybackParamsEntity params) async {
    try {
      return Result.success(await player.play(params));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<void>> stop() async {
    try {
      player.stop();

      return const Result.success(null);
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }
}

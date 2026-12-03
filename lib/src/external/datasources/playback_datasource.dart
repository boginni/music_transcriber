import 'dart:async';
import 'dart:math' as math;

import '../../domain/dto/params/playback_params_entity.dart';
import '../../domain/repositories/audio_repository.dart';
import 'audio_output_datasource.dart';

// Writes only ~120 ms ahead of what is heard, so mixer changes are heard
// almost at once.
class PlaybackDatasource {
  PlaybackDatasource(this.output);

  final AudioOutputDatasource output;

  static const _rate = AudioRepository.sampleRate;
  static const _writeAhead = _rate * 12 ~/ 100;
  static const _tick = Duration(milliseconds: 20);

  AudioSink? _sink;
  Timer? _timer;
  final _clock = Stopwatch();
  int _startFrame = 0;
  int _writtenFrame = 0;

  Future<Duration> play(PlaybackParamsEntity params) async {
    stop();
    final sink = await output.open();
    _sink = sink;
    _startFrame = params.fromFrame;
    _writtenFrame = _startFrame;
    _clock
      ..reset()
      ..start();
    _pump(params);
    _timer = Timer.periodic(_tick, (_) => _pump(params));
    return sink.latency;
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
    _sink?.close();
    _sink = null;
  }

  void _pump(PlaybackParamsEntity params) {
    final sink = _sink;
    if (sink == null) {
      return;
    }
    final end = params.endFrame();
    final elapsed = _clock.elapsedMicroseconds * _rate ~/ 1000000;
    final target = math.min(_startFrame + elapsed + _writeAhead, end);
    if (target > _writtenFrame) {
      sink.write(params.render(_writtenFrame, target));
      _writtenFrame = target;
    }
    final position = math.min(_startFrame + elapsed, end);
    if (position >= end) {
      stop();
      params.onEnd();
      return;
    }
    params.onFrame(position);
  }
}

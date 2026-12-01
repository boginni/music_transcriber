import 'dart:math' as math;
import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/repositories/audio_repository.dart';

/// What a track plays: nothing, the transcription through the synth, or the
/// original recording of that part (to compare against).
enum TrackSource { off, synth, original }

/// One mixer strip: a transcribed part, or a recording (full mix, drums).
class MixTrack {
  MixTrack({
    required this.id,
    required this.name,
    this.originalUrl,
    this.notes,
    this.program,
    this.source = TrackSource.synth,
  });

  /// Ids of the recording-only tracks.
  static const mixId = 'mix';
  static const drumsId = 'drums';

  final String id;
  final String name;

  /// The real recording of this part, if there is one.
  final String? originalUrl;

  /// Transcribed notes, flat: start_s, end_s, midi, ...
  /// null: recording-only track.
  final Float64List? notes;

  /// General MIDI program the notes are played with.
  int? program;
  TrackSource source;
  double volume = 0.8;
  bool loading = false;

  /// Interleaved stereo PCM per source, made on demand.
  final Map<TrackSource, Int16List> pcm = {};

  bool get hasSynth => notes != null;

  /// The tempo the synth audio in [pcm] was made at (1: as transcribed).
  double synthSpeed = 1;

  /// What it plays at [speed]: a recording only at its own speed (slowing
  /// it would need time-stretching, which loses quality); the synth is made
  /// at the speed it's played at.
  Int16List? activePcmAt(double speed) =>
      source == TrackSource.original && speed != 1 ? null : pcm[source];

  /// Silent at [speed] although selected (a recording, not at 100%).
  bool silencedAt(double speed) =>
      source == TrackSource.original && speed != 1 && originalUrl != null;
}

/// The mixer and transport.
class PlayerStore extends ChangeNotifier
    implements ValueListenable<PlayerStore> {
  @override
  PlayerStore get value => this;

  static const rate = AudioRepository.sampleRate;

  List<MixTrack> _tracks = const [];
  bool _playing = false;
  int _positionFrame = 0;
  double _speed = 1;
  double master = 0.8;
  Failure? _failure;

  List<MixTrack> get tracks => _tracks;

  bool get playing => _playing;

  /// Playback tempo, 1 = as transcribed. Positions and lengths below are in
  /// the song's own time; frames are in played audio.
  double get speed => _speed;

  set speed(double value) {
    _speed = value;
    notifyListeners();
  }

  int get positionFrame => _positionFrame;

  Failure? get failure => _failure;

  set tracks(List<MixTrack> value) {
    _tracks = value;
    notifyListeners();
  }

  set playing(bool value) {
    _playing = value;
    notifyListeners();
  }

  set positionFrame(int value) {
    _positionFrame = value;
    notifyListeners();
  }

  /// How long written audio takes to be heard.
  Duration outputLatency = Duration.zero;

  set failure(Failure? value) {
    _failure = value;
    notifyListeners();
  }

  /// Tracks changed in place (source, volume, loading...).
  void touch() => notifyListeners();

  int get lengthFrames => _tracks
      .expand(
        (t) => t.pcm.entries
            .where((e) => _speed == 1 || e.key != TrackSource.original)
            .map((e) => e.value),
      )
      .fold(0, (m, p) => math.max(m, p.length ~/ 2));

  Duration get position => _frames(_positionFrame);

  Duration get length => _frames(lengthFrames);

  bool get loading => _tracks.any((t) => t.loading);

  /// Where in the song is coming out of the speakers right now (lags what
  /// was written by the output latency): for visuals that must match what
  /// is heard.
  double get audibleSeconds {
    final t = _positionFrame / rate;
    final latency = outputLatency.inMicroseconds / 1e6;
    return (_playing && t > latency ? t - latency : t) * _speed;
  }

  /// Song time of a played frame.
  Duration _frames(int frames) =>
      Duration(microseconds: (frames * 1000000 * _speed / rate).round());

  /// The played frame of a song time.
  int frameAt(Duration songTime) =>
      (songTime.inMicroseconds * rate / 1000000 / _speed).round();
}

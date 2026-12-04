import 'dart:math' as math;

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';
import 'package:sheet_music/sheet_music.dart';

import '../../../domain/dto/entities/transcription/synth_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/synth_sound.dart';
import '../../../domain/repositories/audio_repository.dart';
import 'mix_track.dart';

class PlayerStore extends ChangeNotifier
    implements ValueListenable<PlayerStoreState>, ScorePlayhead {
  PlayerStoreState _state = PlayerStoreState.empty();

  PlayerStoreState get state => _state;

  set state(PlayerStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  PlayerStoreState get value => _state;

  @override
  double get seconds => _state.audibleSeconds;

  @override
  bool get playing => _state.playing;

  @override
  double get speed => _state.speed;
}

sealed class PlayerStoreState {
  const PlayerStoreState();

  factory PlayerStoreState.empty() = PlayerStoreEmptyState;

  factory PlayerStoreState.loaded({
    required List<MixTrack> tracks,
    List<SynthInstrumentEntity> instruments,
    SynthSound sound,
    bool playing,
    int positionFrame,
    double speed,
    double master,
    Duration outputLatency,
    Failure? failure,
  }) = PlayerStoreLoadedState;

  static const rate = AudioRepository.sampleRate;

  List<MixTrack> get tracks;

  List<SynthInstrumentEntity> get instruments;

  SynthSound get sound;

  bool get playing;

  int get positionFrame;

  // Positions and lengths are in the song's own time; frames are in played
  // audio, which runs at speed times the song's tempo.
  double get speed;

  Duration get outputLatency;

  Failure? get failure;

  int get lengthFrames;

  // What is coming out of the speakers now, behind what was written by the
  // output latency: for visuals that must match what is heard.
  double get audibleSeconds {
    final t = positionFrame / rate;
    final latency = outputLatency.inMicroseconds / 1e6;
    return (playing && t > latency ? t - latency : t) * speed;
  }

  Duration get position => _songTime(positionFrame);

  Duration get length => _songTime(lengthFrames);

  bool get isEmpty => lengthFrames == 0;

  bool get loading => tracks.any((t) => t.loading);

  int frameAt(Duration songTime) =>
      (songTime.inMicroseconds * rate / 1000000 / speed).round();

  Duration _songTime(int frames) =>
      Duration(microseconds: (frames * 1000000 * speed / rate).round());
}

class PlayerStoreEmptyState extends PlayerStoreState {
  const PlayerStoreEmptyState();

  @override
  List<MixTrack> get tracks => const [];

  @override
  List<SynthInstrumentEntity> get instruments => const [];

  @override
  SynthSound get sound => SynthSound.soundFont;

  @override
  bool get playing => false;

  @override
  int get positionFrame => 0;

  @override
  double get speed => 1;

  @override
  Duration get outputLatency => Duration.zero;

  @override
  Failure? get failure => null;

  @override
  int get lengthFrames => 0;
}

class PlayerStoreLoadedState extends PlayerStoreState {
  const PlayerStoreLoadedState({
    required this.tracks,
    this.instruments = const [],
    this.sound = SynthSound.soundFont,
    this.playing = false,
    this.positionFrame = 0,
    this.speed = 1,
    this.master = 0.8,
    this.outputLatency = Duration.zero,
    this.failure,
  });

  @override
  final List<MixTrack> tracks;

  @override
  final List<SynthInstrumentEntity> instruments;

  @override
  final SynthSound sound;

  @override
  final bool playing;

  @override
  final int positionFrame;

  @override
  final double speed;

  final double master;

  @override
  final Duration outputLatency;

  @override
  final Failure? failure;

  @override
  int get lengthFrames => tracks
      .expand(
        (t) => t.pcm.entries
            .where((e) => speed == 1 || e.key != TrackSource.original)
            .map((e) => e.value),
      )
      .fold(0, (m, p) => math.max(m, p.length ~/ 2));

  PlayerStoreLoadedState copyWith({
    List<MixTrack>? tracks,
    List<SynthInstrumentEntity>? instruments,
    SynthSound? sound,
    bool? playing,
    int? positionFrame,
    double? speed,
    Duration? outputLatency,
    Failure? Function()? failure,
  }) {
    return PlayerStoreLoadedState(
      tracks: tracks ?? this.tracks,
      instruments: instruments ?? this.instruments,
      sound: sound ?? this.sound,
      playing: playing ?? this.playing,
      positionFrame: positionFrame ?? this.positionFrame,
      speed: speed ?? this.speed,
      master: master,
      outputLatency: outputLatency ?? this.outputLatency,
      failure: failure == null ? this.failure : failure(),
    );
  }
}

import 'package:music_synth/music_synth.dart';
import 'dart:math' as math;

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';
import 'package:sheet_music/sheet_music.dart';

class PlayerStore extends ChangeNotifier
    implements ValueListenable<PlayerStoreState>, ScorePlayhead {
  PlayerStoreState _state = PlayerStoreState.initial();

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

  factory PlayerStoreState.initial() = PlayerStoreInitialState;

  factory PlayerStoreState.success({
    required List<MixTrackEntity> tracks,
    List<SynthInstrumentEntity> instruments,
    SynthSoundEnum sound,
    bool playing,
    int positionFrame,
    double speed,
    double master,
    Duration outputLatency,
    Failure? failure,
  }) = PlayerStoreSuccessState;

  static const rate = pcmSampleRate;

  List<MixTrackEntity> get tracks;

  List<SynthInstrumentEntity> get instruments;

  SynthSoundEnum get sound;

  bool get playing;

  int get positionFrame;

  /// The rate played audio runs at against the song's tempo, see [frameAt].
  ///
  /// QUIRK: positions and lengths are in the song's own time; frames are in
  /// played audio.
  double get speed;

  Duration get outputLatency;

  Failure? get failure;

  int get lengthFrames;

  /// The second coming out of the speakers now, [outputLatency] behind.
  ///
  /// Visuals that must match what is heard use it, not [positionFrame].
  double get audibleSeconds {
    final seconds = positionFrame / rate;
    final latency = outputLatency.inMicroseconds / 1e6;

    return (playing && seconds > latency ? seconds - latency : seconds) * speed;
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

class PlayerStoreInitialState extends PlayerStoreState {
  const PlayerStoreInitialState();

  @override
  List<MixTrackEntity> get tracks => const [];

  @override
  List<SynthInstrumentEntity> get instruments => const [];

  @override
  SynthSoundEnum get sound => SynthSoundEnum.soundFont;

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

class PlayerStoreSuccessState extends PlayerStoreState {
  const PlayerStoreSuccessState({
    required this.tracks,
    this.instruments = const [],
    this.sound = SynthSoundEnum.soundFont,
    this.playing = false,
    this.positionFrame = 0,
    this.speed = 1,
    this.master = 0.8,
    this.outputLatency = Duration.zero,
    this.failure,
  });

  @override
  final List<MixTrackEntity> tracks;

  @override
  final List<SynthInstrumentEntity> instruments;

  @override
  final SynthSoundEnum sound;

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
            .where((e) => speed == 1 || e.key != TrackSourceEnum.original)
            .map((e) => e.value),
      )
      .fold(0, (m, p) => math.max(m, p.length ~/ 2));

  PlayerStoreSuccessState copyWith({
    List<MixTrackEntity>? tracks,
    List<SynthInstrumentEntity>? instruments,
    SynthSoundEnum? sound,
    bool? playing,
    int? positionFrame,
    double? speed,
    Duration? outputLatency,
    Failure? Function()? failure,
  }) {
    return PlayerStoreSuccessState(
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

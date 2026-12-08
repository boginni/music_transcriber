import 'package:music_synth/music_synth.dart';
import 'mix_track_ids.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/repositories/audio_repository.dart';
import 'player_store.dart';

class PlayerController {
  final AudioRepository repository;
  final PlayerStore store;

  const PlayerController(this.repository, {required this.store});

  static const skipBy = Duration(seconds: 5);

  Future<void> loadSheet(SheetEntity sheet, {Duration? position}) async {
    pause();
    store.state = PlayerStoreState.loaded(
      instruments: store.state.instruments,
      sound: store.state.sound,
      tracks: [
        for (final p in sheet.includedParts)
          MixTrackEntity(
            id: p.id,
            name: p.name,
            originalUrl: p.originalUrl,
            notes: p.playNotes,
            program: p.program,
            percussion: p.percussion,
          ),
        MixTrackEntity(
          id: MixTrackIds.mix,
          name: '',
          originalUrl: sheet.mixUrl,
          source: TrackSourceEnum.off,
        ),
        if (sheet.drumsUrl case final drums?
            when !sheet.includedParts.any((p) => p.percussion))
          MixTrackEntity(
            id: MixTrackIds.drums,
            name: '',
            originalUrl: drums,
            source: TrackSourceEnum.off,
          ),
      ],
    );
    await Future.wait([
      _loadInstruments(),
      for (final t in store.state.tracks) _ensure(t.id),
    ]);
    if (position != null) {
      seek(position);
    }
  }

  Future<void> _loadInstruments() async {
    if (store.state.instruments.isNotEmpty) {
      return;
    }
    final sound = store.state.sound;
    final result = await repository.getInstruments(sound);

    if (result.isFailure) {
      _update((s) => s.copyWith(failure: () => result.failure));
      result.failure.throwError();
    }

    _update(
      (s) => s.sound == sound ? s.copyWith(instruments: result.success) : s,
    );
  }

  // The parts are rendered again with the other engine, from the same spot.
  Future<void> setSound(SynthSoundEnum sound) async {
    final state = store.state;
    if (state is! PlayerStoreLoadedState || sound == state.sound) {
      return;
    }
    final wasPlaying = state.playing;
    pause();
    _update(
      (s) => s.copyWith(
        sound: sound,
        instruments: const [],
        tracks: [for (final t in s.tracks) t.withoutPcm(TrackSourceEnum.synth)],
      ),
    );
    await Future.wait([
      _loadInstruments(),
      for (final t in store.state.tracks) _ensure(t.id),
    ]);
    if (wasPlaying && store.state.sound == sound) {
      await play();
    }
  }

  Future<void> loadRecording(String url) async {
    pause();
    store.state = PlayerStoreState.loaded(
      tracks: [
        MixTrackEntity(
          id: MixTrackIds.mix,
          name: '',
          originalUrl: url,
          source: TrackSourceEnum.original,
        ),
      ],
    );
    await _ensure(MixTrackIds.mix);
  }

  // Recordings of one length played together, only `audible` heard: solo()
  // switches between them at the same spot, for A/B listening.
  Future<void> loadRecordings(
    Map<String, String> recordings, {
    String? audible,
  }) async {
    final before = {for (final t in store.state.tracks) t.id: t};
    final position = store.state.positionFrame;
    pause();
    final on = audible ?? recordings.keys.firstOrNull;
    TrackSourceEnum sourceOf(String id) =>
        id == on ? TrackSourceEnum.original : TrackSourceEnum.off;
    final tracks = [
      for (final MapEntry(key: id, value: url) in recordings.entries)
        if (before[id] case final t? when t.originalUrl == url)
          t.copyWith(source: sourceOf(id))
        else
          MixTrackEntity(
            id: id,
            name: id,
            originalUrl: url,
            source: sourceOf(id),
          ),
    ];
    final keepsPosition = tracks.any((t) => before.containsKey(t.id));
    store.state = PlayerStoreState.loaded(
      tracks: tracks,
      positionFrame: keepsPosition ? position : 0,
    );
    await Future.wait([
      for (final t in tracks) _ensure(t.id, source: TrackSourceEnum.original),
    ]);
    _update(
      (s) => s.copyWith(
        positionFrame: math.min(s.positionFrame, s.lengthFrames),
      ),
    );
  }

  void solo(String id) {
    _update(
      (s) => s.copyWith(
        tracks: [
          for (final t in s.tracks)
            t.copyWith(
              source: t.id == id
                  ? TrackSourceEnum.original
                  : TrackSourceEnum.off,
            ),
        ],
      ),
    );
  }

  void unload() {
    pause();
    store.state = PlayerStoreState.empty();
  }

  Future<void> setSource(String id, TrackSourceEnum source) async {
    _updateTrack(id, (t) => t.copyWith(source: source));
    await _ensure(id);
  }

  void setVolume(String id, double volume) {
    _updateTrack(id, (t) => t.copyWith(volume: volume));
  }

  // The parts are synthesized again with their notes stretched, so they
  // sound as clean as at full speed; recordings go silent meanwhile.
  Future<void> setSpeed(double speed) async {
    final state = store.state;
    if (state is! PlayerStoreLoadedState || speed == state.speed) {
      return;
    }
    final at = state.position;
    final wasPlaying = state.playing;
    pause();
    _update(
      (s) => s.copyWith(
        speed: speed,
        tracks: [
          for (final t in s.tracks)
            t.synthSpeed == speed ? t : t.withoutPcm(TrackSourceEnum.synth),
        ],
      ),
    );
    await Future.wait([for (final t in store.state.tracks) _ensure(t.id)]);
    if (store.state.speed != speed) {
      return;
    }
    seek(at);
    if (wasPlaying) {
      await play();
    }
  }

  Future<void> setProgram(String id, int program) async {
    _updateTrack(
      id,
      (t) => t.copyWith(program: program).withoutPcm(TrackSourceEnum.synth),
    );
    await _ensure(id);
  }

  Future<void> play({Duration? until}) async {
    final state = store.state;
    if (state is! PlayerStoreLoadedState || state.playing || state.isEmpty) {
      return;
    }
    final from = state.positionFrame >= state.lengthFrames
        ? 0
        : state.positionFrame;
    final stopFrame = until == null ? null : state.frameAt(until);
    int endFrame() {
      final length = store.state.lengthFrames;
      return stopFrame == null ? length : math.min(stopFrame, length);
    }

    store.state = state.copyWith(
      playing: true,
      positionFrame: from,
      failure: () => null,
    );
    final result = await repository.play(
      PlaybackParamsEntity(
        fromFrame: from,
        endFrame: endFrame,
        render: _render,
        onFrame: (frame) => _update((s) => s.copyWith(positionFrame: frame)),
        onEnd: () => _update(
          (s) => s.copyWith(
            playing: false,
            positionFrame: stopFrame == null ? 0 : endFrame(),
          ),
        ),
      ),
    );
    if (result.isFailure) {
      _update(
        (s) => s.copyWith(playing: false, failure: () => result.failure),
      );
      result.failure.throwError();
    }
    if (!store.state.playing) {
      repository.stop();
      return;
    }
    _update((s) => s.copyWith(outputLatency: result.success));
  }

  void pause() {
    repository.stop();
    if (store.state.playing) {
      _update((s) => s.copyWith(playing: false));
    }
  }

  void togglePlay() => store.state.playing ? pause() : unawaited(play());

  void stop() {
    pause();
    _update((s) => s.copyWith(positionFrame: 0));
  }

  void skip(Duration by) => seek(store.state.position + by);

  Future<void> playRange(Duration start, Duration end) async {
    seek(start);
    await play(until: end);
  }

  void seek(Duration to) {
    final wasPlaying = store.state.playing;
    pause();
    _update(
      (s) => s.copyWith(
        positionFrame: s.frameAt(to).clamp(0, s.lengthFrames),
      ),
    );
    if (wasPlaying) {
      unawaited(play());
    }
  }

  void dispose() => pause();

  Int16List _render(int from, int to) {
    final state = store.state;
    if (state is! PlayerStoreLoadedState) {
      return Int16List((to - from) * 2);
    }
    return PcmMixer.mix(
      state.tracks,
      from,
      to,
      master: state.master,
      speed: state.speed,
    );
  }

  void _update(
    PlayerStoreLoadedState Function(PlayerStoreLoadedState state) change,
  ) {
    final state = store.state;
    if (state is PlayerStoreLoadedState) {
      store.state = change(state);
    }
  }

  void _updateTrack(
    String id,
    MixTrackEntity Function(MixTrackEntity track) change,
  ) {
    _update(
      (s) => s.copyWith(
        tracks: [for (final t in s.tracks) t.id == id ? change(t) : t],
      ),
    );
  }

  Future<void> _ensure(String id, {TrackSourceEnum? source}) async {
    final track = store.state.tracks.where((t) => t.id == id).firstOrNull;
    if (track == null) {
      return;
    }
    final wanted = source ?? track.source;
    final notes = track.notes;
    final url = track.originalUrl;
    if (wanted == TrackSourceEnum.off ||
        track.pcm.containsKey(wanted) ||
        (wanted == TrackSourceEnum.synth ? notes == null : url == null)) {
      return;
    }
    final speed = store.state.speed;
    final sound = store.state.sound;
    final program = track.program ?? 0;
    _updateTrack(id, (t) => t.copyWith(loading: true));
    final result = wanted == TrackSourceEnum.synth
        ? await repository.synthesize(
            SynthesizeParamsEntity(
              notes: _stretched(notes!, speed),
              program: program,
              sound: sound,
              percussion: track.percussion,
            ),
          )
        : await repository.loadRecording(url!);
    if (result.isFailure) {
      _updateTrack(id, (t) => t.copyWith(loading: false));
      _update((s) => s.copyWith(failure: () => result.failure));
      result.failure.throwError();
    }
    _updateTrack(id, (t) {
      final done = t.copyWith(loading: false);
      final sameTrack = identical(t.notes, notes) && t.originalUrl == url;
      if (!sameTrack) {
        return done;
      }
      if (wanted != TrackSourceEnum.synth) {
        return done.withPcm(wanted, result.success);
      }
      final latest =
          (t.program ?? 0) == program &&
          store.state.speed == speed &&
          store.state.sound == sound;
      return latest
          ? done.withPcm(wanted, result.success).copyWith(synthSpeed: speed)
          : done;
    });
  }

  static Float64List _stretched(Float64List notes, double speed) {
    if (speed == 1) {
      return notes;
    }
    final out = Float64List.fromList(notes);
    for (var i = 0; i + 2 < out.length; i += 3) {
      out[i] /= speed;
      out[i + 1] /= speed;
    }
    return out;
  }
}

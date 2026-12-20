import 'package:music_synth/music_synth.dart';
import 'mix_track_ids.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/repositories/audio_repository.dart';
import 'player_store.dart';

const playerSkip = Duration(seconds: 5);

class PlayerController {
  final AudioRepository repository;
  final PlayerStore store;

  const PlayerController(this.repository, {required this.store});

  Future<void> loadSheet(SheetEntity sheet, {Duration? position}) async {
    final drumsUrl = sheet.drumsUrl;
    final hasNoDrumsPart = sheet.includedParts.every(
      (part) => part.percussion == false,
    );

    pause();
    store.state = PlayerStoreState.success(
      instruments: store.state.instruments,
      sound: store.state.sound,
      tracks: [
        for (final part in sheet.includedParts)
          MixTrackEntity(
            id: part.id,
            name: part.name,
            originalUrl: part.originalUrl,
            notes: part.playNotes,
            program: part.program,
            percussion: part.percussion,
          ),

        MixTrackEntity(
          id: mixTrackId,
          name: '',
          originalUrl: sheet.mixUrl,
          source: TrackSourceEnum.off,
        ),
        if (drumsUrl != null && hasNoDrumsPart)
          MixTrackEntity(
            id: drumsTrackId,
            name: '',
            originalUrl: drumsUrl,
            source: TrackSourceEnum.off,
          ),
      ],
    );
    await Future.wait([
      _loadInstruments(),
      for (final track in store.state.tracks) _ensurePcm(track.id),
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
      _updateState((s) => s.copyWith(failure: () => result.failure));
      result.failure.throwError();
    }

    _updateState(
      (s) => s.sound == sound ? s.copyWith(instruments: result.success) : s,
    );
  }

  /// Sets the [SynthSoundEnum], rendering the parts again from the same spot.
  Future<void> setSound(SynthSoundEnum sound) async {
    final state = store.state;

    if (state is! PlayerStoreSuccessState || sound == state.sound) {
      return;
    }

    final wasPlaying = state.playing;

    pause();
    _updateState(
      (s) => s.copyWith(
        sound: sound,
        instruments: const [],
        tracks: [
          for (final track in s.tracks) track.withoutPcm(TrackSourceEnum.synth),
        ],
      ),
    );
    await Future.wait([
      _loadInstruments(),
      for (final track in store.state.tracks) _ensurePcm(track.id),
    ]);

    if (wasPlaying && store.state.sound == sound) {
      await play();
    }
  }

  Future<void> loadRecording(String url) async {
    pause();
    store.state = PlayerStoreState.success(
      tracks: [
        MixTrackEntity(
          id: mixTrackId,
          name: '',
          originalUrl: url,
          source: TrackSourceEnum.original,
        ),
      ],
    );
    await _ensurePcm(mixTrackId);
  }

  /// Loads [recordings] of one length to play together, only [audible] heard.
  ///
  /// [solo] switches between them at the same spot, for A/B listening.
  Future<void> loadRecordings(
    Map<String, String> recordings, {
    String? audible,
  }) async {
    final previousTracks = {
      for (final track in store.state.tracks) track.id: track,
    };

    final position = store.state.positionFrame;

    pause();
    final audibleId = audible ?? recordings.keys.firstOrNull;

    TrackSourceEnum sourceOf(String id) =>
        id == audibleId ? TrackSourceEnum.original : TrackSourceEnum.off;

    MixTrackEntity trackFor(MapEntry<String, String> recording) {
      final id = recording.key;
      final previousTrack = previousTracks[id];
      final isSameRecording = previousTrack?.originalUrl == recording.value;

      if (previousTrack != null && isSameRecording) {
        return previousTrack.copyWith(source: sourceOf(id));
      }

      return MixTrackEntity(
        id: id,
        name: id,
        originalUrl: recording.value,
        source: sourceOf(id),
      );
    }

    final tracks = [
      for (final recording in recordings.entries) trackFor(recording),
    ];

    final shouldKeepPosition = tracks.any(
      (t) => previousTracks.containsKey(t.id),
    );

    store.state = PlayerStoreState.success(
      tracks: tracks,
      positionFrame: shouldKeepPosition ? position : 0,
    );
    await Future.wait([
      for (final track in tracks)
        _ensurePcm(track.id, source: TrackSourceEnum.original),
    ]);
    _updateState(
      (s) => s.copyWith(
        positionFrame: math.min(s.positionFrame, s.lengthFrames),
      ),
    );
  }

  void solo(String id) {
    _updateState(
      (s) => s.copyWith(
        tracks: [
          for (final track in s.tracks)
            track.copyWith(
              source: track.id == id
                  ? TrackSourceEnum.original
                  : TrackSourceEnum.off,
            ),
        ],
      ),
    );
  }

  void unload() {
    pause();
    store.state = PlayerStoreState.initial();
  }

  Future<void> setSource(String id, TrackSourceEnum source) async {
    _updateTrack(id, (t) => t.copyWith(source: source));
    await _ensurePcm(id);
  }

  void setVolume(String id, double volume) {
    _updateTrack(id, (t) => t.copyWith(volume: volume));
  }

  /// Sets the [speed], synthesizing the parts again with stretched notes.
  ///
  /// QUIRK: they sound as clean as at full speed; recordings go silent meanwhile.
  Future<void> setSpeed(double speed) async {
    final state = store.state;

    if (state is! PlayerStoreSuccessState || speed == state.speed) {
      return;
    }

    final position = state.position;
    final wasPlaying = state.playing;

    pause();
    _updateState(
      (s) => s.copyWith(
        speed: speed,
        tracks: [
          for (final track in s.tracks)
            track.synthSpeed == speed
                ? track
                : track.withoutPcm(TrackSourceEnum.synth),
        ],
      ),
    );
    await Future.wait([
      for (final track in store.state.tracks) _ensurePcm(track.id),
    ]);

    if (store.state.speed != speed) {
      return;
    }

    seek(position);

    if (wasPlaying) {
      await play();
    }
  }

  Future<void> setProgram(String id, int program) async {
    _updateTrack(
      id,
      (t) => t.copyWith(program: program).withoutPcm(TrackSourceEnum.synth),
    );
    await _ensurePcm(id);
  }

  Future<void> play({Duration? stopAt}) async {
    final state = store.state;

    if (state is! PlayerStoreSuccessState) {
      return;
    }

    if (state.playing || state.isEmpty) {
      return;
    }

    final startFrame = state.positionFrame >= state.lengthFrames
        ? 0
        : state.positionFrame;
    final stopFrame = stopAt == null ? null : state.frameAt(stopAt);

    int endFrame() {
      final length = store.state.lengthFrames;

      return stopFrame == null ? length : math.min(stopFrame, length);
    }

    store.state = state.copyWith(
      playing: true,
      positionFrame: startFrame,
      failure: () => null,
    );
    final result = await repository.play(
      PlaybackParamsEntity(
        fromFrame: startFrame,
        endFrame: endFrame,
        render: _renderFrames,
        onFrame: (frame) =>
            _updateState((s) => s.copyWith(positionFrame: frame)),
        onEnd: () => _updateState(
          (s) => s.copyWith(
            playing: false,
            positionFrame: stopFrame == null ? 0 : endFrame(),
          ),
        ),
      ),
    );

    if (result.isFailure) {
      _updateState(
        (s) => s.copyWith(playing: false, failure: () => result.failure),
      );
      result.failure.throwError();
    }

    if (store.state.playing == false) {
      unawaited(_stopPlaying());
      return;
    }

    _updateState((s) => s.copyWith(outputLatency: result.success));
  }

  void pause() {
    unawaited(_stopPlaying());

    if (store.state.playing) {
      _updateState((s) => s.copyWith(playing: false));
    }
  }

  Future<void> _stopPlaying() async {
    final stopResult = await repository.stop();

    if (stopResult.isFailure) {
      stopResult.failure.throwError();
    }
  }

  void togglePlay() => store.state.playing ? pause() : unawaited(play());

  void stop() {
    pause();
    _updateState((s) => s.copyWith(positionFrame: 0));
  }

  void skip(Duration jump) => seek(store.state.position + jump);

  Future<void> playRange(Duration start, Duration end) async {
    seek(start);
    await play(stopAt: end);
  }

  void seek(Duration target) {
    final wasPlaying = store.state.playing;

    pause();
    _updateState(
      (s) => s.copyWith(
        positionFrame: s.frameAt(target).clamp(0, s.lengthFrames),
      ),
    );

    if (wasPlaying) {
      unawaited(play());
    }
  }

  void dispose() => pause();

  Int16List _renderFrames(int startFrame, int endFrame) {
    final state = store.state;

    if (state is! PlayerStoreSuccessState) {
      return Int16List((endFrame - startFrame) * 2);
    }

    return mixPcm(
      state.tracks,
      startFrame,
      endFrame,
      master: state.master,
      speed: state.speed,
    );
  }

  void _updateState(
    PlayerStoreSuccessState Function(PlayerStoreSuccessState state) change,
  ) {
    final state = store.state;

    if (state is PlayerStoreSuccessState) {
      store.state = change(state);
    }
  }

  void _updateTrack(
    String id,
    MixTrackEntity Function(MixTrackEntity track) change,
  ) {
    _updateState(
      (s) => s.copyWith(
        tracks: [
          for (final track in s.tracks) track.id == id ? change(track) : track,
        ],
      ),
    );
  }

  Future<void> _ensurePcm(String id, {TrackSourceEnum? source}) async {
    final track = store.state.tracks.where((t) => t.id == id).firstOrNull;

    if (track == null) {
      return;
    }

    final wantedSource = source ?? track.source;
    final notes = track.notes;
    final url = track.originalUrl;

    final isRendered = track.pcm.containsKey(wantedSource);
    final isSilent = wantedSource == TrackSourceEnum.off || isRendered;
    final hasNothingToRender = wantedSource == TrackSourceEnum.synth
        ? notes == null
        : url == null;

    if (isSilent || hasNothingToRender) {
      return;
    }

    final speed = store.state.speed;
    final sound = store.state.sound;
    final program = track.program ?? 0;

    _updateTrack(id, (t) => t.copyWith(loading: true));
    final result = wantedSource == TrackSourceEnum.synth
        ? await repository.synthesize(
            SynthesizeParamsEntity(
              notes: _stretchNotes(notes!, speed),
              program: program,
              sound: sound,
              percussion: track.percussion,
            ),
          )
        : await repository.loadRecording(url!);

    if (result.isFailure) {
      _updateTrack(id, (t) => t.copyWith(loading: false));
      _updateState((s) => s.copyWith(failure: () => result.failure));
      result.failure.throwError();
    }

    _updateTrack(id, (track) {
      final done = track.copyWith(loading: false);
      final isSameTrack =
          identical(track.notes, notes) && track.originalUrl == url;

      if (isSameTrack == false) {
        return done;
      }

      if (wantedSource != TrackSourceEnum.synth) {
        return done.withPcm(wantedSource, result.success);
      }

      final isLatestSynth =
          (track.program ?? 0) == program &&
          store.state.speed == speed &&
          store.state.sound == sound;

      return isLatestSynth
          ? done
                .withPcm(wantedSource, result.success)
                .copyWith(synthSpeed: speed)
          : done;
    });
  }

  static Float64List _stretchNotes(Float64List notes, double speed) {
    if (speed == 1) {
      return notes;
    }

    final stretchedNotes = Float64List.fromList(notes);

    for (var i = 0; i + 2 < stretchedNotes.length; i += 3) {
      stretchedNotes[i] /= speed;
      stretchedNotes[i + 1] /= speed;
    }

    return stretchedNotes;
  }
}

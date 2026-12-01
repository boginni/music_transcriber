import 'dart:async';
import 'dart:math' as math;

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/repositories/audio_repository.dart';
import 'mixer.dart';
import 'player_store.dart';

/// Plays a sheet: each part synthesized from its notes (or its original
/// recording), mixed live and streamed to the speakers only a little ahead
/// of real time, so mute/volume changes are heard almost at once.
class PlayerController {
  final PlayerStore store;
  final AudioRepository repository;

  PlayerController(this.repository, {required this.store});

  static const _rate = PlayerStore.rate;
  static const _writeAhead = _rate * 12 ~/ 100; // ~120 ms
  static const _tick = Duration(milliseconds: 20);

  AudioSink? _sink;
  Timer? _timer;
  final _clock = Stopwatch();
  int _startFrame = 0;
  int _writtenFrame = 0;

  /// Mixer strips for [sheet]: one per part on the sheet, plus the full
  /// recording and drums (off by default). Loads what is selected, then
  /// seeks to [position] (to keep playing from the same spot).
  Future<void> load(SheetEntity sheet, {Duration? position}) async {
    pause();
    store
      ..positionFrame = 0
      ..failure = null
      ..tracks = [
        for (final p in sheet.includedParts)
          MixTrack(
            id: p.id,
            name: p.name,
            originalUrl: p.originalUrl,
            notes: p.playNotes,
            program: p.program,
          ),
        MixTrack(
          id: MixTrack.mixId,
          name: '',
          originalUrl: sheet.mixUrl,
          source: TrackSource.off,
        ),
        if (sheet.drumsUrl case final drums?)
          MixTrack(
            id: MixTrack.drumsId,
            name: '',
            originalUrl: drums,
            source: TrackSource.off,
          ),
      ];
    await Future.wait([for (final t in store.tracks) _ensureLoaded(t)]);
    if (position != null) {
      seek(position);
    }
  }

  Future<void> setSource(MixTrack track, TrackSource source) async {
    track.source = source;
    store.touch();
    await _ensureLoaded(track);
  }

  void setVolume(MixTrack track, double volume) {
    track.volume = volume;
    store.touch();
  }

  /// Plays a part's notes with another instrument.
  Future<void> setProgram(MixTrack track, int program) async {
    track
      ..program = program
      ..pcm.remove(TrackSource.synth);
    await _ensureLoaded(track);
  }

  Future<void> _ensureLoaded(MixTrack track) async {
    final source = track.source;
    if (source == TrackSource.off || track.pcm.containsKey(source)) {
      return;
    }
    final notes = track.notes;
    final url = track.originalUrl;
    final program = track.program ?? 0;
    if (source == TrackSource.synth ? notes == null : url == null) {
      return;
    }
    track.loading = true;
    store.touch();
    final result = source == TrackSource.synth
        ? await repository.synthesize(
            SynthesizeParamsEntity(notes: notes!, program: program),
          )
        : await repository.loadRecording(url!);
    track.loading = false;
    if (result.isFailure) {
      store.failure = result.failure;
      result.failure.throwError();
    }
    // Changed instrument again meanwhile: only the latest counts.
    if (source != TrackSource.synth || track.program == program) {
      track.pcm[source] = result.success;
    }
    store.touch();
  }

  Future<void> play() async {
    if (store.playing || store.lengthFrames == 0) {
      return;
    }
    if (store.positionFrame >= store.lengthFrames) {
      store.positionFrame = 0;
    }
    final result = await repository.openOutput();
    if (result.isFailure) {
      store.failure = result.failure;
      result.failure.throwError();
    }
    final sink = _sink = result.success;
    store
      ..outputLatency = sink.latency
      ..failure = null;
    _startFrame = store.positionFrame;
    _writtenFrame = _startFrame;
    _clock
      ..reset()
      ..start();
    store.playing = true;
    _pump();
    _timer = Timer.periodic(_tick, (_) => _pump());
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
    _sink?.close(); // drops what is still buffered: stops right away
    _sink = null;
    if (store.playing) {
      store.playing = false;
    }
  }

  void togglePlay() => store.playing ? pause() : unawaited(play());

  void seek(Duration to) {
    final wasPlaying = store.playing;
    pause();
    store.positionFrame = (to.inMicroseconds * _rate ~/ 1000000).clamp(
      0,
      store.lengthFrames,
    );
    if (wasPlaying) {
      unawaited(play());
    }
  }

  void _pump() {
    final sink = _sink;
    if (sink == null) {
      return;
    }
    final length = store.lengthFrames;
    final elapsed = _clock.elapsedMicroseconds * _rate ~/ 1000000;
    final target = math.min(_startFrame + elapsed + _writeAhead, length);
    if (target > _writtenFrame) {
      sink.write(
        mixFrames(store.tracks, _writtenFrame, target, master: store.master),
      );
      _writtenFrame = target;
    }
    final position = math.min(_startFrame + elapsed, length);
    if (position >= length) {
      pause();
      store.positionFrame = 0;
      return;
    }
    store.positionFrame = position;
  }

  void dispose() => pause();
}

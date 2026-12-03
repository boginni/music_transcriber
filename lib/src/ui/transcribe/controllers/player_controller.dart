import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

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

  /// Where playback stops on its own (end of a played range); null: the end.
  int? _stopFrame;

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

  /// A recording alone (to preview it before transcribing), at its speed.
  Future<void> loadRecording(String url) async {
    pause();
    store
      ..speed = 1
      ..positionFrame = 0
      ..failure = null
      ..tracks = [
        MixTrack(
          id: MixTrack.mixId,
          name: '',
          originalUrl: url,
          source: TrackSource.original,
        ),
      ];
    await _ensureLoaded(store.tracks.single);
  }

  /// Recordings of the same length, played together time-aligned with only
  /// [audible] heard (the first if null): switching with [solo] keeps the
  /// position, for A/B listening. [recordings]: id -> URL. Keeps the
  /// position if the same ids were loaded (a list that grew).
  Future<void> loadRecordings(
    Map<String, String> recordings, {
    String? audible,
  }) async {
    final keep = store.position;
    final before = {for (final t in store.tracks) t.id: t};
    pause();
    final on = audible ?? recordings.keys.firstOrNull;
    store
      ..speed = 1
      ..failure = null
      ..tracks = [
        for (final MapEntry(key: id, value: url) in recordings.entries)
          // Already loaded: keep its audio.
          if (before[id] case final t? when t.originalUrl == url)
            t..source = id == on ? TrackSource.original : TrackSource.off
          else
            MixTrack(
              id: id,
              name: id,
              originalUrl: url,
              source: id == on ? TrackSource.original : TrackSource.off,
            ),
      ];
    // Loaded ahead, so switching is instant.
    await Future.wait([
      for (final t in store.tracks) _ensureRecording(t),
    ]);
    if (store.tracks.any((t) => before.containsKey(t.id))) {
      seek(keep);
    } else {
      store.positionFrame = 0;
    }
  }

  /// Hear only the track [id] (see [loadRecordings]).
  void solo(String id) {
    for (final t in store.tracks) {
      t.source = t.id == id ? TrackSource.original : TrackSource.off;
    }
    store.touch();
  }

  Future<void> _ensureRecording(MixTrack track) async {
    final url = track.originalUrl;
    if (url == null || track.pcm.containsKey(TrackSource.original)) {
      return;
    }
    track.loading = true;
    store.touch();
    final result = await repository.loadRecording(url);
    track.loading = false;
    if (result.isFailure) {
      store.failure = result.failure;
      store.touch();
      result.failure.throwError();
    }
    track.pcm[TrackSource.original] = result.success;
    store.touch();
  }

  /// Nothing to play.
  void unload() {
    pause();
    store
      ..positionFrame = 0
      ..tracks = const [];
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

  /// Plays at [speed] times the tempo, from the same spot in the song. The
  /// parts are synthesized again with their notes stretched, so the sound
  /// is as clean as at full speed; recordings are silent meanwhile.
  Future<void> setSpeed(double speed) async {
    if (speed == store.speed) {
      return;
    }
    final at = store.position;
    final wasPlaying = store.playing;
    pause();
    store.speed = speed;
    for (final t in store.tracks) {
      if (t.synthSpeed != speed) {
        t.pcm.remove(TrackSource.synth);
      }
    }
    await Future.wait([for (final t in store.tracks) _ensureLoaded(t)]);
    if (store.speed != speed) {
      return; // changed again meanwhile
    }
    seek(at);
    if (wasPlaying) {
      await play();
    }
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
    final speed = store.speed;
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
            SynthesizeParamsEntity(
              notes: _stretched(notes!, speed),
              program: program,
            ),
          )
        : await repository.loadRecording(url!);
    track.loading = false;
    if (result.isFailure) {
      store.failure = result.failure;
      result.failure.throwError();
    }
    // Changed instrument or speed again meanwhile: only the latest counts.
    if (source != TrackSource.synth ||
        (track.program == program && store.speed == speed)) {
      track.pcm[source] = result.success;
      if (source == TrackSource.synth) {
        track.synthSpeed = speed;
      }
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
    _stopFrame = null;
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

  /// Back to the start, not playing.
  void stop() {
    pause();
    store.positionFrame = 0;
  }

  /// Jumps [by] (negative: back), keeping on playing.
  void skip(Duration by) => seek(store.position + by);

  /// Plays from [start] and stops at [end].
  Future<void> playRange(Duration start, Duration end) async {
    seek(start);
    _stopFrame = _frame(end);
    await play();
  }

  void seek(Duration to) {
    final wasPlaying = store.playing;
    pause();
    store.positionFrame = _frame(to).clamp(0, store.lengthFrames);
    if (wasPlaying) {
      unawaited(play());
    }
  }

  int _frame(Duration songTime) => store.frameAt(songTime);

  /// Notes (start_s, end_s, midi, ...) played at [speed] times the tempo.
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

  void _pump() {
    final sink = _sink;
    if (sink == null) {
      return;
    }
    final length = math.min(
      store.lengthFrames,
      _stopFrame ?? store.lengthFrames,
    );
    final elapsed = _clock.elapsedMicroseconds * _rate ~/ 1000000;
    final target = math.min(_startFrame + elapsed + _writeAhead, length);
    if (target > _writtenFrame) {
      sink.write(
        mixFrames(
          store.tracks,
          _writtenFrame,
          target,
          master: store.master,
          speed: store.speed,
        ),
      );
      _writtenFrame = target;
    }
    final position = math.min(_startFrame + elapsed, length);
    if (position >= length) {
      final atRangeEnd = _stopFrame != null;
      pause();
      // A range stays where it ended; the whole song goes back to the start.
      store.positionFrame = atRangeEnd ? length : 0;
      return;
    }
    store.positionFrame = position;
  }

  void dispose() => pause();
}

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'synth.dart';

/// What a track plays: nothing, the transcription through the app's synth,
/// or the original separated audio (to compare against).
enum TrackSource { off, synth, original }

class MixTrack {
  MixTrack({
    required this.id,
    required this.name,
    this.originalUrl,
    this.notes,
    this.program,
    this.source = TrackSource.synth,
  });

  final String id;
  final String name;

  /// The real recording of this part (a separated stem), if there is one.
  final String? originalUrl;

  /// The transcribed notes, flat: start_s, end_s, midi, start_s, ...
  /// null: original-only track (full recording, drums).
  final Float64List? notes;
  int? program;
  bool get hasSynth => notes != null;
  TrackSource source;
  double volume = 0.8;
  bool loading = false;

  /// Interleaved stereo 16-bit PCM @ 44.1k, per source, downloaded on demand.
  final Map<TrackSource, Int16List> pcm = {};

  Int16List? get activePcm => pcm[source];
}

/// Mixes the enabled tracks live and streams them to PipeWire's `pw-play`,
/// staying only a little ahead of real time so mute/volume changes are heard
/// almost immediately. Needs no native Flutter audio plugin.
class MixPlayer extends ChangeNotifier {
  MixPlayer(this._dio, this.tracks);

  static const rate = 44100;
  static const _lead = rate * 12 ~/ 100; // write ~120 ms ahead
  static const _tick = Duration(milliseconds: 20);

  /// pw-play's default node latency: what's heard lags what was written.
  static const _outputLatency = 0.1;

  final Dio _dio;
  final List<MixTrack> tracks;
  double master = 0.8;

  Process? _proc;
  Timer? _timer;
  final _clock = Stopwatch();
  int _startFrame = 0;
  int _writtenFrame = 0;
  int _positionFrame = 0;
  String? error;

  bool get playing => _proc != null;
  Duration get position =>
      Duration(microseconds: _positionFrame * 1000000 ~/ rate);

  /// Position of the sound actually coming out of the speakers, for visuals
  /// that must line up with what's heard (score following).
  double get audiblePositionSeconds {
    final t = _positionFrame / rate;
    return playing && t > _outputLatency ? t - _outputLatency : t;
  }

  int get lengthFrames => tracks
      .expand((t) => t.pcm.values)
      .fold(0, (m, p) => math.max(m, p.length ~/ 2));
  Duration get length => Duration(microseconds: lengthFrames * 1000000 ~/ rate);

  /// Downloads every track's currently selected source.
  Future<void> loadActive() =>
      Future.wait([for (final t in tracks) _ensureLoaded(t)]);

  Future<void> setSource(MixTrack t, TrackSource s) async {
    t.source = s;
    notifyListeners();
    await _ensureLoaded(t);
  }

  void setLoading(MixTrack t, bool v) {
    t.loading = v;
    notifyListeners();
  }

  void setVolume(MixTrack t, double v) {
    t.volume = v;
    notifyListeners();
  }

  /// Plays a track's notes with another General MIDI instrument.
  Future<void> setProgram(MixTrack t, int program) async {
    t
      ..program = program
      ..pcm.remove(TrackSource.synth);
    await _ensureLoaded(t);
  }

  Future<void> _ensureLoaded(MixTrack t) async {
    final source = t.source;
    if (source == TrackSource.off || t.pcm.containsKey(source)) return;
    final notes = t.notes;
    final url = t.originalUrl;
    if (source == TrackSource.synth ? notes == null : url == null) return;
    final program = t.program ?? 0;
    t.loading = true;
    notifyListeners();
    try {
      if (source == TrackSource.synth) {
        final pcm = await renderPart(notes!, program);
        // Changed instrument again while rendering: keep only the latest.
        if (t.program == program) t.pcm[source] = pcm;
      } else {
        final res = await _dio.get<List<int>>(
          url!,
          options: Options(responseType: ResponseType.bytes),
        );
        t.pcm[source] = parseWav(Uint8List.fromList(res.data!));
      }
    } catch (e) {
      error = 'Could not load ${t.name}: $e';
    } finally {
      t.loading = false;
      notifyListeners();
    }
  }

  Future<void> play() async {
    if (playing || lengthFrames == 0) return;
    if (_positionFrame >= lengthFrames) _positionFrame = 0;
    try {
      final proc = await Process.start('pw-play', [
        '--raw',
        '--rate',
        '$rate',
        '--channels',
        '2',
        '--format',
        's16',
        '-',
      ]);
      _proc = proc;
      unawaited(proc.stdin.done.catchError((_) {}));
    } on ProcessException catch (e) {
      error = 'Could not start pw-play (PipeWire): ${e.message}';
      notifyListeners();
      return;
    }
    _startFrame = _positionFrame;
    _writtenFrame = _startFrame;
    _clock
      ..reset()
      ..start();
    _pump();
    _timer = Timer.periodic(_tick, (_) => _pump());
    notifyListeners();
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
    _proc?.kill(); // drops whatever is still buffered: stops right away
    _proc = null;
    notifyListeners();
  }

  void seek(Duration to) {
    final wasPlaying = playing;
    if (wasPlaying) pause();
    _positionFrame = (to.inMicroseconds * rate ~/ 1000000).clamp(
      0,
      lengthFrames,
    );
    notifyListeners();
    if (wasPlaying) play();
  }

  void _pump() {
    final proc = _proc;
    if (proc == null) return;
    final elapsed = _clock.elapsedMicroseconds * rate ~/ 1000000;
    _positionFrame = math.min(_startFrame + elapsed, lengthFrames);

    final target = math.min(_startFrame + elapsed + _lead, lengthFrames);
    if (target > _writtenFrame) {
      proc.stdin.add(mixRange(_writtenFrame, target).buffer.asUint8List());
      _writtenFrame = target;
    }
    if (_positionFrame >= lengthFrames) {
      pause();
      _positionFrame = 0;
    }
    notifyListeners();
  }

  /// Mixed interleaved stereo PCM for frames [from, to).
  @visibleForTesting
  Int16List mixRange(int from, int to) {
    final out = Float32List((to - from) * 2);
    for (final t in tracks) {
      final pcm = t.activePcm;
      if (pcm == null || t.volume == 0) continue;
      final g = t.volume * master;
      final end = math.min(to * 2, pcm.length);
      for (var i = from * 2; i < end; i++) {
        out[i - from * 2] += pcm[i] * g;
      }
    }
    final pcmOut = Int16List(out.length);
    for (var i = 0; i < out.length; i++) {
      pcmOut[i] = out[i].round().clamp(-32768, 32767);
    }
    return pcmOut;
  }

  @override
  void dispose() {
    pause();
    super.dispose();
  }
}

/// Minimal WAV reader for what the server produces: PCM 16-bit, 44.1k.
/// Mono files are duplicated to stereo.
@visibleForTesting
Int16List parseWav(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  String tag(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
  if (tag(0) != 'RIFF' || tag(8) != 'WAVE') {
    throw const FormatException('not a WAV file');
  }
  var channels = 2;
  var pos = 12;
  while (pos + 8 <= bytes.length) {
    final id = tag(pos);
    final size = data.getUint32(pos + 4, Endian.little);
    final body = pos + 8;
    if (id == 'fmt ') {
      channels = data.getUint16(body + 2, Endian.little);
      final sampleRate = data.getUint32(body + 4, Endian.little);
      final bits = data.getUint16(body + 14, Endian.little);
      if (sampleRate != MixPlayer.rate || bits != 16) {
        throw FormatException('expected 44.1kHz 16-bit, got $sampleRate/$bits');
      }
    } else if (id == 'data') {
      final n = math.min(size, bytes.length - body) ~/ 2;
      final start = bytes.offsetInBytes + body;
      // Fast path: view the bytes directly (needs 2-byte alignment; x86 and
      // ARM are little-endian like WAV).
      final samples = start.isEven
          ? bytes.buffer.asInt16List(start, n)
          : Int16List.fromList([
              for (var i = 0; i < n; i++)
                data.getInt16(body + i * 2, Endian.little),
            ]);
      if (channels == 2) return samples;
      final stereo = Int16List(n * 2);
      for (var i = 0; i < n; i++) {
        stereo[i * 2] = samples[i];
        stereo[i * 2 + 1] = samples[i];
      }
      return stereo;
    }
    pos = body + size + (size.isOdd ? 1 : 0);
  }
  throw const FormatException('WAV has no data chunk');
}

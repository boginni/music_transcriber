import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// A small wavetable synthesizer: turns a part's notes into audio on the
/// device, so trying another instrument is instant and needs no server.
///
/// Each instrument is a harmonic recipe (one cycle of its waveform) plus an
/// envelope: plucked/struck sounds fade and get duller, bowed/blown ones hold
/// and may get vibrato. It's a sketch of the instrument, not a sample.
class Patch {
  const Patch({
    required this.harmonics,
    this.attack = 0.005,
    this.decay = 0.3,
    this.sustain = 0.8,
    this.release = 0.12,
    this.fade = 0,
    this.dullAfter = 0,
    this.vibrato = 0,
    this.gain = 1,
  });

  /// Amplitude of harmonic 1, 2, 3, ...
  final List<double> harmonics;
  final double attack;

  /// Time to fall from the attack peak to [sustain].
  final double decay;
  final double sustain;
  final double release;

  /// Plucked/struck: seconds for a held note to fade to ~1/e (0 = holds).
  final double fade;

  /// Plucked/struck: seconds for the upper harmonics to die away (0 = never).
  final double dullAfter;

  /// Vibrato depth in semitones (after the note has settled).
  final double vibrato;
  final double gain;
}

List<double> _saw(int n, [double tilt = 1]) => [
  for (var h = 1; h <= n; h++) 1 / math.pow(h, tilt),
];
List<double> _square(int n) => [
  for (var h = 1; h <= n; h++) h.isOdd ? 1 / h : 0,
];

const _piano = Patch(
  harmonics: [1, 0.55, 0.32, 0.22, 0.12, 0.09, 0.05, 0.04, 0.02],
  attack: 0.003,
  decay: 0.08,
  sustain: 0.75,
  fade: 1.6,
  dullAfter: 0.35,
  release: 0.25,
);
const _pluck = Patch(
  harmonics: [1, 0.6, 0.45, 0.3, 0.2, 0.15, 0.1, 0.06],
  attack: 0.002,
  decay: 0.05,
  sustain: 0.8,
  fade: 1.1,
  dullAfter: 0.2,
  release: 0.15,
);
const _bowed = Patch(
  harmonics: [1, 0.5, 0.33, 0.25, 0.2, 0.16, 0.13, 0.11, 0.09, 0.08],
  attack: 0.09,
  decay: 0.2,
  sustain: 0.9,
  release: 0.2,
  vibrato: 0.12,
  gain: 0.8,
);
const _brass = Patch(
  harmonics: [1, 0.9, 0.7, 0.55, 0.42, 0.32, 0.22, 0.15, 0.1],
  attack: 0.04,
  decay: 0.15,
  sustain: 0.8,
  release: 0.12,
  vibrato: 0.05,
  gain: 0.7,
);
const _reed = Patch(
  harmonics: [1, 0.75, 0.55, 0.45, 0.32, 0.22, 0.15, 0.1],
  attack: 0.035,
  sustain: 0.85,
  release: 0.1,
  vibrato: 0.08,
  gain: 0.75,
);

/// General MIDI programs the app offers, with the patch that plays each.
final Map<int, (String, Patch)> instruments = {
  0: ('Grand Piano', _piano),
  4: (
    'Electric Piano',
    const Patch(
      harmonics: [1, 0.15, 0.05, 0.12],
      attack: 0.003,
      decay: 0.1,
      sustain: 0.8,
      fade: 2,
      dullAfter: 0.15,
      release: 0.3,
    ),
  ),
  9: (
    'Glockenspiel',
    const Patch(
      harmonics: [1, 0, 0, 0.25, 0, 0, 0, 0, 0, 0.1],
      attack: 0.001,
      decay: 0.02,
      sustain: 0.9,
      fade: 0.6,
      release: 0.4,
      gain: 0.7,
    ),
  ),
  16: (
    'Organ',
    const Patch(
      harmonics: [1, 0.8, 0.6, 0.5, 0, 0.3, 0, 0.25],
      attack: 0.01,
      sustain: 1,
      release: 0.05,
      gain: 0.6,
    ),
  ),
  19: (
    'Church Organ',
    const Patch(
      harmonics: [1, 1, 0.5, 0.6, 0.2, 0.35, 0.1, 0.3, 0, 0.15],
      attack: 0.06,
      sustain: 1,
      release: 0.25,
      gain: 0.5,
    ),
  ),
  24: (
    'Nylon Guitar',
    const Patch(
      harmonics: [1, 0.45, 0.25, 0.12, 0.07, 0.04],
      attack: 0.003,
      decay: 0.05,
      sustain: 0.8,
      fade: 1.2,
      dullAfter: 0.25,
      release: 0.15,
    ),
  ),
  25: ('Steel Guitar', _pluck),
  27: (
    'Clean Electric Guitar',
    const Patch(
      harmonics: [1, 0.5, 0.35, 0.25, 0.18, 0.1, 0.06],
      attack: 0.002,
      decay: 0.08,
      sustain: 0.85,
      fade: 2.2,
      dullAfter: 0.5,
      release: 0.12,
    ),
  ),
  30: (
    'Distortion Guitar',
    Patch(
      harmonics: _saw(24, 0.7),
      attack: 0.004,
      sustain: 0.9,
      release: 0.08,
      gain: 0.45,
    ),
  ),
  32: (
    'Acoustic Bass',
    const Patch(
      harmonics: [1, 0.4, 0.2, 0.1, 0.05],
      attack: 0.004,
      decay: 0.06,
      sustain: 0.85,
      fade: 1,
      dullAfter: 0.25,
      release: 0.1,
      gain: 1.2,
    ),
  ),
  33: (
    'Electric Bass',
    const Patch(
      harmonics: [1, 0.55, 0.3, 0.18, 0.1, 0.06],
      attack: 0.003,
      decay: 0.08,
      sustain: 0.85,
      fade: 2.5,
      dullAfter: 0.4,
      release: 0.08,
      gain: 1.2,
    ),
  ),
  38: (
    'Synth Bass',
    Patch(
      harmonics: _saw(16),
      attack: 0.003,
      decay: 0.25,
      sustain: 0.6,
      release: 0.06,
      gain: 0.9,
    ),
  ),
  40: ('Violin', _bowed),
  41: ('Viola', _bowed),
  42: ('Cello', _bowed),
  43: ('Contrabass', _bowed),
  46: (
    'Harp',
    const Patch(
      harmonics: [1, 0.3, 0.12, 0.05],
      attack: 0.002,
      decay: 0.03,
      sustain: 0.9,
      fade: 1.5,
      dullAfter: 0.3,
      release: 0.6,
    ),
  ),
  47: (
    'Timpani',
    const Patch(
      harmonics: [1, 0.5, 0.25, 0.1],
      attack: 0.002,
      decay: 0.05,
      sustain: 0.8,
      fade: 0.8,
      release: 0.5,
      gain: 1.1,
    ),
  ),
  48: (
    'Strings',
    Patch(
      harmonics: _saw(14),
      attack: 0.22,
      sustain: 0.9,
      release: 0.35,
      vibrato: 0.06,
      gain: 0.6,
    ),
  ),
  50: (
    'Synth Strings',
    Patch(
      harmonics: _saw(12, 1.3),
      attack: 0.3,
      sustain: 0.9,
      release: 0.45,
      gain: 0.6,
    ),
  ),
  52: (
    'Choir',
    const Patch(
      harmonics: [1, 0.35, 0.2, 0.08, 0.04],
      attack: 0.18,
      sustain: 0.9,
      release: 0.3,
      vibrato: 0.1,
      gain: 0.8,
    ),
  ),
  55: (
    'Orchestra Hit',
    Patch(
      harmonics: _saw(16),
      attack: 0.002,
      decay: 0.05,
      sustain: 0.8,
      fade: 0.25,
      release: 0.15,
      gain: 0.7,
    ),
  ),
  56: ('Trumpet', _brass),
  57: ('Trombone', _brass),
  58: ('Tuba', _brass),
  60: (
    'French Horn',
    const Patch(
      harmonics: [1, 0.6, 0.35, 0.2, 0.1, 0.05],
      attack: 0.06,
      sustain: 0.85,
      release: 0.18,
      gain: 0.85,
    ),
  ),
  61: ('Brass Section', _brass),
  65: ('Alto Sax', _reed),
  66: ('Tenor Sax', _reed),
  67: ('Baritone Sax', _reed),
  68: (
    'Oboe',
    const Patch(
      harmonics: [0.6, 1, 0.8, 0.5, 0.35, 0.25, 0.15],
      attack: 0.03,
      sustain: 0.85,
      release: 0.08,
      vibrato: 0.06,
      gain: 0.7,
    ),
  ),
  69: (
    'English Horn',
    const Patch(
      harmonics: [0.8, 1, 0.6, 0.35, 0.2, 0.1],
      attack: 0.035,
      sustain: 0.85,
      release: 0.1,
      vibrato: 0.06,
      gain: 0.7,
    ),
  ),
  70: (
    'Bassoon',
    const Patch(
      harmonics: [1, 0.8, 0.6, 0.4, 0.25, 0.15],
      attack: 0.04,
      sustain: 0.85,
      release: 0.1,
      gain: 0.8,
    ),
  ),
  71: (
    'Clarinet',
    Patch(
      harmonics: _square(9),
      attack: 0.03,
      sustain: 0.85,
      release: 0.08,
      gain: 0.8,
    ),
  ),
  73: (
    'Flute',
    const Patch(
      harmonics: [1, 0.25, 0.08, 0.03],
      attack: 0.06,
      sustain: 0.9,
      release: 0.1,
      vibrato: 0.1,
    ),
  ),
  80: (
    'Square Lead',
    Patch(
      harmonics: _square(15),
      attack: 0.005,
      sustain: 0.85,
      release: 0.05,
      gain: 0.55,
    ),
  ),
  81: (
    'Saw Lead',
    Patch(
      harmonics: _saw(20),
      attack: 0.005,
      sustain: 0.85,
      release: 0.06,
      vibrato: 0.05,
      gain: 0.5,
    ),
  ),
  89: (
    'Warm Pad',
    const Patch(
      harmonics: [1, 0.4, 0.2, 0.1, 0.05],
      attack: 0.45,
      sustain: 0.9,
      release: 0.7,
      gain: 0.7,
    ),
  ),
};

Patch patchFor(int program) =>
    (instruments[program] ?? instruments[_nearest(program)]!).$2;

/// Closest offered program (GM groups instruments by family in blocks of 8).
int _nearest(int program) => instruments.keys.reduce(
  (a, b) => (a - program).abs() <= (b - program).abs() ? a : b,
);

const sampleRate = 44100;
const _tableSize = 2048;

/// One cycle of [harmonics], keeping only those below [maxHarmonic] (so high
/// notes don't alias), normalized to peak 1.
Float32List _table(List<double> harmonics, int maxHarmonic) {
  final t = Float32List(_tableSize);
  final n = math.min(harmonics.length, maxHarmonic);
  for (var h = 1; h <= n; h++) {
    final a = harmonics[h - 1];
    if (a == 0) continue;
    for (var i = 0; i < _tableSize; i++) {
      t[i] += a * math.sin(2 * math.pi * h * i / _tableSize);
    }
  }
  var peak = 0.0;
  for (final v in t) {
    peak = math.max(peak, v.abs());
  }
  if (peak > 0) {
    for (var i = 0; i < _tableSize; i++) {
      t[i] /= peak;
    }
  }
  return t;
}

/// Renders [notes] (flat: start_s, end_s, midi, start_s, ...) with [program]
/// to interleaved stereo 16-bit PCM at [sampleRate]. Runs in a background
/// isolate: a whole song's part takes a moment.
Future<Int16List> renderPart(Float64List notes, int program) =>
    compute(_render, (notes, program));

Int16List _render((Float64List, int) args) => synthesize(args.$1, args.$2);

@visibleForTesting
Int16List synthesize(Float64List notes, int program) {
  final patch = patchFor(program);
  var lastEnd = 0.0;
  for (var i = 1; i < notes.length; i += 3) {
    lastEnd = math.max(lastEnd, notes[i]);
  }
  final frames = ((lastEnd + patch.release + 0.05) * sampleRate).ceil();
  final mix = Float32List(frames);

  // Tables per octave band: fewer harmonics as the pitch goes up.
  final bright = <int, Float32List>{};
  final dull = <int, Float32List>{};
  Float32List tableFor(Map<int, Float32List> cache, List<double> h, int band) =>
      cache.putIfAbsent(band, () {
        final f = 440 * math.pow(2, (band * 12 + 6 - 69) / 12);
        return _table(h, math.max(1, (18000 / f).floor()));
      });
  final dullHarmonics = [
    for (final (i, a) in patch.harmonics.indexed) a / (1 + i * i * 0.8),
  ];

  const level = 0.16;
  final sr = sampleRate.toDouble();
  for (var n = 0; n + 2 < notes.length; n += 3) {
    final start = notes[n];
    final end = math.max(notes[n + 1], start + 0.03);
    final midi = notes[n + 2];
    final band = (midi / 12).floor();
    final hiTable = tableFor(bright, patch.harmonics, band);
    final loTable = patch.dullAfter > 0
        ? tableFor(dull, dullHarmonics, band)
        : hiTable;
    final freq = 440 * math.pow(2, (midi - 69) / 12).toDouble();
    // Low notes fade slower, high notes faster (like real strings).
    final fade = patch.fade > 0
        ? patch.fade * math.pow(2, (60 - midi) / 24).toDouble()
        : 0.0;

    final first = (start * sr).round();
    final held = ((end - start) * sr).round();
    final total = held + (patch.release * sr).round();
    var phase = 0.0;
    var releaseFrom = 0.0;
    final gain = level * patch.gain;
    // exp(-t / x), advanced by one multiply per sample.
    final fadeStep = fade > 0 ? math.exp(-1 / (fade * sr)) : 1.0;
    final dullStep = patch.dullAfter > 0
        ? math.exp(-1 / (patch.dullAfter * sr))
        : 1.0;
    var fading = 1.0;
    var brightness = 1.0;
    for (var i = 0; i < total; i++) {
      final at = first + i;
      if (at < 0) continue;
      if (at >= frames) break;
      final t = i / sr;

      double env;
      if (t < patch.attack) {
        env = t / patch.attack;
      } else if (t < patch.attack + patch.decay) {
        env = 1 - (1 - patch.sustain) * (t - patch.attack) / patch.decay;
      } else {
        env = patch.sustain;
      }
      env *= fading;
      fading *= fadeStep;
      if (i < held) {
        releaseFrom = env;
      } else {
        env = releaseFrom * (1 - (i - held) / (total - held));
      }

      var f = freq;
      if (patch.vibrato > 0 && t > 0.25) {
        // 2^(x/12) ~ 1 + x*ln2/12 for the small x of a vibrato.
        f *= 1 + patch.vibrato * 0.0578 * math.sin(2 * math.pi * 5.5 * t);
      }
      phase += f * _tableSize / sr;
      if (phase >= _tableSize) phase -= _tableSize;
      final idx = phase.toInt();
      final frac = phase - idx;
      final next = (idx + 1) & (_tableSize - 1);
      var v = hiTable[idx] + (hiTable[next] - hiTable[idx]) * frac;
      if (!identical(loTable, hiTable)) {
        final d = loTable[idx] + (loTable[next] - loTable[idx]) * frac;
        v = d + (v - d) * brightness;
        brightness *= dullStep;
      }
      mix[at] += v * env * gain;
    }
  }

  final out = Int16List(frames * 2);
  for (var i = 0; i < frames; i++) {
    // Gentle saturation instead of hard clipping when many notes pile up.
    final x = mix[i];
    final s = (x / (1 + x.abs() * 0.3) * 32767).round().clamp(-32768, 32767);
    out[i * 2] = s;
    out[i * 2 + 1] = s;
  }
  return out;
}

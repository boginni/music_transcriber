import 'dart:math' as math;
import 'dart:typed_data';

import 'wavetable_synth.dart' show sampleRate;

// A tiny synthesized kit for the simple synth: swept sines for the kick and
// toms, filtered noise for the snare and cymbals. Keys are General MIDI drums.
enum _Voice { kick, snare, tom, closedHat, openHat, cymbal, click }

_Voice _voiceOf(int key) => switch (key) {
  35 || 36 => _Voice.kick,
  37 || 38 || 39 || 40 => _Voice.snare,
  41 || 43 || 45 || 47 || 48 || 50 => _Voice.tom,
  42 || 44 => _Voice.closedHat,
  46 => _Voice.openHat,
  49 || 51 || 52 || 53 || 55 || 57 || 59 => _Voice.cymbal,
  _ => _Voice.click,
};

double _seconds(_Voice v) => switch (v) {
  _Voice.kick => 0.35,
  _Voice.snare => 0.22,
  _Voice.tom => 0.4,
  _Voice.closedHat => 0.06,
  _Voice.openHat => 0.35,
  _Voice.cymbal => 1.4,
  _Voice.click => 0.08,
};

// Renders drum hits (flat: start_s, end_s, key, ...) to interleaved stereo
// 16-bit PCM at sampleRate.
Int16List synthesizeDrums(Float64List notes) {
  var lastEnd = 0.0;
  for (var i = 0; i + 2 < notes.length; i += 3) {
    lastEnd = math.max(
      lastEnd,
      notes[i] + _seconds(_voiceOf(notes[i + 2].round())),
    );
  }
  final frames = ((lastEnd + 0.05) * sampleRate).ceil();
  final mix = Float32List(frames);
  var seed = 0x2545F491;
  double noise() {
    seed ^= seed << 13;
    seed ^= seed >> 17;
    seed ^= seed << 5;
    seed &= 0xFFFFFFFF;
    return seed / 0x7FFFFFFF - 1;
  }

  for (var i = 0; i + 2 < notes.length; i += 3) {
    final key = notes[i + 2].round();
    final voice = _voiceOf(key);
    final from = (notes[i] * sampleRate).round();
    final length = (_seconds(voice) * sampleRate).round();
    // Higher tom keys are higher drums.
    final tomHz = 80.0 + (key - 41) * 12;
    var phase = 0.0;
    var previous = 0.0;
    for (var n = 0; n < length && from + n < frames; n++) {
      final t = n / sampleRate;
      final decay = math.exp(-t / (_seconds(voice) / 5));
      final white = noise();
      final hiss = white - previous; // a first difference: brighter noise
      previous = white;
      final v = switch (voice) {
        _Voice.kick => () {
          phase += (50 + 90 * math.exp(-t * 30)) / sampleRate;
          return math.sin(2 * math.pi * phase) * decay;
        }(),
        _Voice.tom => () {
          phase += tomHz * (1 + 0.5 * math.exp(-t * 20)) / sampleRate;
          return math.sin(2 * math.pi * phase) * decay * 0.8;
        }(),
        _Voice.snare => () {
          phase += 185 / sampleRate;
          return (white * 0.6 + math.sin(2 * math.pi * phase) * 0.4) * decay;
        }(),
        _Voice.closedHat || _Voice.openHat => hiss * decay * 0.35,
        _Voice.cymbal => hiss * decay * 0.3,
        _Voice.click => white * decay * 0.3,
      };
      mix[from + n] += v * 0.7;
    }
  }

  final out = Int16List(frames * 2);
  for (var i = 0; i < frames; i++) {
    final x = mix[i];
    final s = (x / (1 + x.abs() * 0.3) * 32767).round().clamp(-32768, 32767);
    out[i * 2] = s;
    out[i * 2 + 1] = s;
  }
  return out;
}

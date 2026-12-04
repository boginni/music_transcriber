import 'dart:math' as math;

import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:dart_melty_soundfont/soundfont.dart';

class SoundFontRenderer {
  SoundFontRenderer(this.soundFont, {required this.sampleRate});

  final SoundFont soundFont;
  final int sampleRate;

  static const _velocity = 100;
  static const _block = 512;
  // Room for the release and the reverb after the last note ends.
  static const _tailSeconds = 2.0;

  // Bank 0: melodic instruments; bank 128: drum kits.
  List<(int, String, bool)> get presets => [
    for (final p in soundFont.presets)
      if (p.bankNumber == 0 || p.bankNumber == 128)
        (p.patchNumber, p.name.trim(), p.bankNumber == 128),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  static const _percussionChannel = 9;
  // Drum samples ring out on their own; a hit's note-off is only a moment
  // after it, which would cut cymbals short.
  static const _hitSeconds = 1.5;

  // notes: flat start_s, end_s, midi triples.
  Int16List render(Float64List notes, int program, {bool percussion = false}) {
    final synth = Synthesizer.load(
      soundFont,
      SynthesizerSettings(sampleRate: sampleRate, maximumPolyphony: 128),
    );
    final channel = percussion ? _percussionChannel : 0;
    synth.processMidiMessage(
      channel: channel,
      command: 0xC0,
      data1: program,
      data2: 0,
    );

    final events = _events(notes, percussion: percussion);
    final lastEnd = events.isEmpty ? 0 : events.last.frame;
    final total = lastEnd + (_tailSeconds * sampleRate).round();
    final out = Int16List(total * 2);
    final left = Float32List(_block);
    final right = Float32List(_block);
    final held = <int, int>{};

    var frame = 0;
    var next = 0;
    while (frame < total) {
      while (next < events.length && events[next].frame <= frame) {
        _apply(synth, channel, events[next++], held);
      }
      final until = next < events.length ? events[next].frame : total;
      final count = (until - frame).clamp(1, _block);
      final l = Float32List.sublistView(left, 0, count);
      final r = Float32List.sublistView(right, 0, count);
      synth.render(l, r);
      for (var i = 0; i < count; i++) {
        out[(frame + i) * 2] = _toInt16(l[i]);
        out[(frame + i) * 2 + 1] = _toInt16(r[i]);
      }
      frame += count;
    }
    return out;
  }

  // Overlapping notes of one pitch end every voice of that key on the first
  // note-off, so a key only goes off when its last note ends.
  static void _apply(
    Synthesizer synth,
    int channel,
    _Event e,
    Map<int, int> held,
  ) {
    if (e.on) {
      held[e.key] = (held[e.key] ?? 0) + 1;
      synth.noteOn(channel: channel, key: e.key, velocity: _velocity);
      return;
    }
    final left = (held[e.key] ?? 1) - 1;
    held[e.key] = left;
    if (left <= 0) {
      synth.noteOff(channel: channel, key: e.key);
    }
  }

  List<_Event> _events(Float64List notes, {required bool percussion}) {
    final events = <_Event>[];
    for (var i = 0; i + 2 < notes.length; i += 3) {
      final key = notes[i + 2].round();
      if (key < 0 || key > 127) {
        continue;
      }
      final start = (notes[i] * sampleRate).round();
      final seconds = percussion
          ? math.max(notes[i + 1], notes[i] + _hitSeconds)
          : notes[i + 1];
      final end = (seconds * sampleRate).round();
      events
        ..add(_Event(start, key, on: true))
        ..add(_Event(end > start ? end : start + 1, key, on: false));
    }
    return events..sort((a, b) {
      final byFrame = a.frame.compareTo(b.frame);
      if (byFrame != 0) {
        return byFrame;
      }
      return a.on == b.on ? 0 : (a.on ? 1 : -1);
    });
  }

  static int _toInt16(double v) => (v * 32767).round().clamp(-32768, 32767);
}

class _Event {
  const _Event(this.frame, this.key, {required this.on});

  final int frame;
  final int key;
  final bool on;
}

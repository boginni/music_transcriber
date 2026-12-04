import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/domain/repositories/audio_repository.dart';
import 'package:music_transcriber/src/external/datasources/soundfont_datasource.dart';

const _soundFont = 'packages/app_assets/assets/resources/fluid_r3_gm.sf2';

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(await File(key).readAsBytes());
}

double _rms(Int16List pcm, double from, double to) {
  const rate = AudioRepository.sampleRate;
  final a = (from * rate).round() * 2;
  final b = (to * rate).round() * 2;
  var sum = 0.0;
  for (var i = a; i < b; i++) {
    sum += pcm[i] * pcm[i].toDouble();
  }
  return sum == 0 ? 0 : (sum / (b - a));
}

void main() {
  final synth = SoundFontDatasource(_FileBundle(), soundFontKey: _soundFont);

  test(
    'given the GM SoundFont '
    'when its instruments are listed '
    'then every melodic General MIDI program and its drum kits are offered',
    () async {
      final instruments = await synth.instruments();

      final melodic = instruments.where((i) => !i.percussion);
      final kits = instruments.where((i) => i.percussion);
      expect(melodic.map((i) => i.program), List.generate(128, (i) => i));
      expect(melodic.first.name, isNotEmpty);
      expect(kits.map((i) => i.program), contains(0));
    },
    skip: !File(_soundFont).existsSync(),
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'given a melody '
    'when it is synthesized with two programs '
    'then it sounds while the notes play, fades after, and each program '
    'sounds different',
    () async {
      final notes = Float64List.fromList([
        0, 1, 60, //
        1, 2, 64, //
        1, 2, 64, //
        2, 3, 67, //
      ]);

      final piano = await synth.synthesize(
        SynthesizeParamsEntity(notes: notes, program: 0),
      );
      final violin = await synth.synthesize(
        SynthesizeParamsEntity(notes: notes, program: 40),
      );

      expect(piano.length, (3 + 2) * AudioRepository.sampleRate * 2);
      expect(_rms(piano, 0.1, 0.9), greaterThan(1e4));
      expect(_rms(piano, 4.5, 5), lessThan(_rms(piano, 0.1, 0.9) / 100));
      expect(piano, isNot(equals(violin)));
    },
    skip: !File(_soundFont).existsSync(),
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'given a busy three-minute part '
    'when it is synthesized '
    'then it renders well faster than real time',
    () async {
      await synth.instruments();
      final notes = Float64List.fromList([
        for (var i = 0; i < 180 * 8; i++) ...[
          i / 8,
          i / 8 + 0.3,
          (48 + (i * 7) % 36).toDouble(),
        ],
      ]);
      final watch = Stopwatch()..start();

      await synth.synthesize(SynthesizeParamsEntity(notes: notes, program: 0));

      // ignore: avoid_print
      print('3 min rendered in ${watch.elapsedMilliseconds} ms');
      expect(watch.elapsed, lessThan(const Duration(seconds: 30)));
    },
    skip: !File(_soundFont).existsSync(),
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'given drum hits '
    'when they are synthesized on a kit '
    'then they sound on the percussion channel and ring past their note-off',
    () async {
      final beat = Float64List.fromList([
        0, 0.2, 36, //
        0.5, 0.7, 38, //
        1, 1.2, 49, //
      ]);

      final kit = await synth.synthesize(
        SynthesizeParamsEntity(notes: beat, program: 0, percussion: true),
      );
      final piano = await synth.synthesize(
        SynthesizeParamsEntity(notes: beat, program: 0),
      );

      expect(_rms(kit, 0, 0.3), greaterThan(1e4));
      expect(_rms(kit, 1.3, 1.6), greaterThan(1e3));
      expect(kit, isNot(equals(piano)));
    },
    skip: !File(_soundFont).existsSync(),
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

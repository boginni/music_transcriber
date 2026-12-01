import 'dart:typed_data';

import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/domain/repositories/audio_repository.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/mixer.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/player_controller.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/player_store.dart';
import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../fixtures/sheet_fixture.dart';

class MockAudioRepository extends Mock implements AudioRepository {}

class FakeSynthesizeParams extends Fake implements SynthesizeParamsEntity {}

void main() {
  const rate = PlayerStore.rate;
  late MockAudioRepository audio;
  late PlayerController player;
  final synthesized = <Float64List>[];

  setUpAll(() => registerFallbackValue(FakeSynthesizeParams()));

  setUp(() {
    synthesized.clear();
    audio = MockAudioRepository();
    // The synth renders until the last note ends; a recording is 8 s.
    when(() => audio.synthesize(any())).thenAnswer((i) async {
      final notes =
          (i.positionalArguments.single as SynthesizeParamsEntity).notes;
      synthesized.add(notes);
      var end = 0.0;
      for (var n = 1; n < notes.length; n += 3) {
        end = end > notes[n] ? end : notes[n];
      }
      return Result.success(
        Int16List((end * rate).ceil() * 2)..fillRange(0, 2, 1000),
      );
    });
    when(() => audio.loadRecording(any())).thenAnswer(
      (_) async =>
          Result.success(Int16List(rate * 8 * 2)..fillRange(0, 2, 1000)),
    );
    player = PlayerController(audio, store: PlayerStore());
  });

  test(
    'given a sheet at half speed '
    'then the parts are synthesized with their notes stretched, '
    'the song time stays the same and recordings are left out',
    () async {
      final sheet = SheetModel.fromJson(sheetJson(), baseUrl: 'http://s');
      await player.load(sheet);
      final mix = player.store.tracks.firstWhere((t) => t.id == MixTrack.mixId);
      await player.setSource(mix, TrackSource.original);
      // The parts' own length (the recording is silent when slowed).
      final partsFrames = player.store.tracks
          .where((t) => t.hasSynth)
          .map((t) => t.pcm[TrackSource.synth]!.length ~/ 2)
          .reduce((a, b) => a > b ? a : b);
      player.seek(const Duration(seconds: 1));
      synthesized.clear();

      await player.setSpeed(0.5);

      final original = sheet.includedParts.first.playNotes;
      final slow = synthesized.first;
      expect(slow[0], original[0] * 2); // start
      expect(slow[1], original[1] * 2); // end
      expect(slow[2], original[2]); // same pitch
      final store = player.store;
      expect(store.position.inMilliseconds, closeTo(1000, 1));
      expect(store.positionFrame, rate * 2); // 1 s of song = 2 s played
      expect(store.lengthFrames, closeTo(partsFrames * 2, 2));
      expect(
        store.length.inMilliseconds,
        closeTo(partsFrames * 1000 / rate, 1),
      );
      expect(mix.silencedAt(store.speed), isTrue);
      final first = mixFrames(store.tracks, 0, 1, master: 1, speed: 0.5);
      final synthOnly = store.tracks
          .where((t) => t.hasSynth)
          .fold(0, (sum, t) => sum + (t.activePcmAt(0.5)![0] * 0.8).round());
      expect(first[0], synthOnly);

      await player.setSpeed(1);
      expect(mix.silencedAt(1), isFalse);
      expect(store.position.inMilliseconds, closeTo(1000, 1));
    },
  );
}

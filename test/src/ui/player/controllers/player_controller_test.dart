import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/synth_instrument_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/synth_sound.dart';
import 'package:music_transcriber/src/domain/dto/params/playback_params_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
import 'package:music_transcriber/src/ui/player/controllers/mix_frames.dart';
import 'package:music_transcriber/src/ui/player/controllers/mix_track.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_controller.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_store.dart';

import '../../../fixtures/mocks.dart';
import '../../../fixtures/sheet_fixture.dart';

void main() {
  const rate = PlayerStoreState.rate;
  late MockAudioRepository audio;
  late PlayerController player;
  final synthesized = <Float64List>[];

  setUpAll(registerFallbacks);

  setUp(() {
    synthesized.clear();
    audio = silentAudio();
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
      await player.loadSheet(sheet);
      await player.setSource(MixTrack.mixId, TrackSource.original);
      final partsFrames = player.store.state.tracks
          .where((t) => t.hasSynth)
          .map((t) => t.pcm[TrackSource.synth]!.length ~/ 2)
          .reduce((a, b) => a > b ? a : b);
      player.seek(const Duration(seconds: 1));
      synthesized.clear();

      await player.setSpeed(0.5);

      final original = sheet.includedParts.first.playNotes;
      final slow = synthesized.first;
      expect(slow[0], original[0] * 2);
      expect(slow[1], original[1] * 2);
      expect(slow[2], original[2]);
      final state = player.store.state;
      expect(state.position.inMilliseconds, closeTo(1000, 1));
      expect(state.positionFrame, rate * 2);
      expect(state.lengthFrames, closeTo(partsFrames * 2, 2));
      final mix = state.tracks.firstWhere((t) => t.id == MixTrack.mixId);
      expect(mix.silencedAt(state.speed), isTrue);
      final first = mixFrames(state.tracks, 0, 1, master: 1, speed: 0.5);
      final synthOnly = state.tracks
          .where((t) => t.hasSynth)
          .fold(0, (sum, t) => sum + (t.activePcmAt(0.5)![0] * 0.8).round());
      expect(first[0], synthOnly);

      await player.setSpeed(1);
      expect(player.store.state.position.inMilliseconds, closeTo(1000, 1));
    },
  );

  test(
    'given a loaded recording '
    'when played to its end '
    'then the playhead follows the output and goes back to the start',
    () async {
      PlaybackParamsEntity? params;
      when(() => audio.play(any())).thenAnswer((i) async {
        params = i.positionalArguments.single as PlaybackParamsEntity;
        return const Result.success(Duration(milliseconds: 50));
      });
      await player.loadRecording('http://s/recording.wav');

      await player.play();

      expect(player.store.state.playing, isTrue);
      expect(player.store.state.outputLatency.inMilliseconds, 50);
      expect(params!.endFrame(), rate * 8);
      expect(params!.render(0, 1), [640, 640]);
      params!.onFrame(rate * 4);
      expect(player.store.state.position, const Duration(seconds: 4));
      params!.onEnd();
      expect(player.store.state.playing, isFalse);
      expect(player.store.state.positionFrame, 0);
    },
  );

  test(
    'given the output fails '
    'when playing '
    'then playback stops with the failure shown and reported',
    () async {
      when(
        () => audio.play(any()),
      ).thenAnswer((_) async => const Result.failure(TestFailure()));
      await player.loadRecording('http://s/recording.wav');

      await expectLater(player.play(), throwsA(isA<TestFailure>()));

      expect(player.store.state.playing, isFalse);
      expect(player.store.state.failure, isA<TestFailure>());
    },
  );

  test(
    'given recordings loaded together '
    'when one is soloed '
    'then only it is heard, from the same spot',
    () async {
      await player.loadRecordings({
        'clip': 'http://s/clip.wav',
        'cut': 'http://s/cut.wav',
      });
      player.seek(const Duration(seconds: 2));

      player.solo('cut');

      final sources = {
        for (final t in player.store.state.tracks) t.id: t.source,
      };
      expect(sources, {'clip': TrackSource.off, 'cut': TrackSource.original});
      expect(player.store.state.position, const Duration(seconds: 2));
    },
  );

  test(
    'given a sheet played with the SoundFont '
    'when the simple synth is chosen '
    'then every part is rendered again with it and its instruments offered',
    () async {
      const simple = [SynthInstrumentEntity(program: 0, name: 'Piano')];
      when(
        () => audio.getInstruments(SynthSound.simple),
      ).thenAnswer((_) async => const Result.success(simple));
      final sheet = SheetModel.fromJson(sheetJson(), baseUrl: 'http://s');
      await player.loadSheet(sheet);
      final parts = player.store.state.tracks.where((t) => t.hasSynth).length;
      clearInteractions(audio);

      await player.setSound(SynthSound.simple);

      final sounds = verify(
        () => audio.synthesize(captureAny()),
      ).captured.map((p) => (p as SynthesizeParamsEntity).sound);
      expect(sounds, List.filled(parts, SynthSound.simple));
      expect(player.store.state.sound, SynthSound.simple);
      expect(player.store.state.instruments, simple);
      expect(
        player.store.state.tracks
            .where((t) => t.hasSynth)
            .every((t) => t.pcm.containsKey(TrackSource.synth)),
        isTrue,
      );
    },
  );

  test(
    'given a sheet with a drum part '
    'when it is loaded '
    'then the drums play from their part, on a kit, with no separate drums track',
    () async {
      final json = sheetJson();
      json['parts'] = [
        ...(json['parts'] as List),
        {
          'id': 'drums',
          'name': 'Drums',
          'notes': 1,
          'included': true,
          'original': '/files/drums.wav',
          'program': 25,
          'percussion': true,
          'play': [
            [0.0, 0.2, 36],
          ],
        },
      ];
      final sheet = SheetModel.fromJson(json, baseUrl: 'http://s');

      await player.loadSheet(sheet);

      final tracks = player.store.state.tracks;
      expect(tracks.map((t) => t.id), ['piano', 'bass', 'drums', 'mix']);
      final drums = tracks.firstWhere((t) => t.id == 'drums');
      expect((drums.percussion, drums.hasSynth), (true, true));
      expect(drums.originalUrl, 'http://s/files/drums.wav');
      final kit = verify(() => audio.synthesize(captureAny())).captured
          .cast<SynthesizeParamsEntity>()
          .singleWhere((p) => p.percussion);
      expect(kit.program, 25);
      expect(kit.notes, [0.0, 0.2, 36.0]);
    },
  );
}

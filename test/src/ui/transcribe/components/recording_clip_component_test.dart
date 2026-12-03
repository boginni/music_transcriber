import 'dart:typed_data';

import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/ui/transcribe/components/recording_clip_component.dart';
import 'package:music_transcriber/src/ui/transcribe/controllers/player_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../material_app_testing.dart';

const _recording = RecordingEntity(
  id: 'fedcba987654',
  title: 'song',
  duration: Duration(seconds: 100),
  peaks: [0.2, 0.5, 1, 0.5, 0.2],
  url: 'http://s/recording.wav',
);

void main() {
  late PlayerStore player;
  ClipEntity? transcribed;
  ClipEntity? played;
  ClipEntity? raw;
  ClipEntity? manual;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialAppTesting(
        builder: (context) => Scaffold(
          // The project page scrolls it with the clips below.
          body: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: player,
              builder: (context, child) => RecordingClipComponent(
                recording: _recording,
                initial: _recording.whole,
                player: player,
                onTogglePlay: () {},
                onStop: () {},
                onSkip: (_) {},
                onSeek: (_) {},
                onPlayClip: (clip) => played = clip,
                onAnalyze: (clip) => transcribed = clip,
                onTranscribeRaw: (clip) => raw = clip,
                onChooseInstruments: (clip) => manual = clip,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    transcribed = null;
    played = null;
    raw = null;
    player = PlayerStore()
      ..tracks = [
        MixTrack(
          id: MixTrack.mixId,
          name: '',
          originalUrl: _recording.url,
          source: TrackSource.original,
        )..pcm[TrackSource.original] = Int16List(PlayerStore.rate * 2 * 100),
      ];
  });

  testWidgets(
    'given the playhead somewhere '
    'when the part is set to start and end there '
    'then that part is played and transcribed',
    (tester) async {
      await pump(tester);
      expect(find.text('0:00.0 – 1:40.0 (1:40.0)'), findsOneWidget);

      player.positionFrame = PlayerStore.rate * 20;
      await tester.pump();
      await tester.tap(find.text('Start here'));
      player.positionFrame = PlayerStore.rate * 80;
      await tester.pump();
      await tester.tap(find.text('End here'));
      await tester.pump();
      expect(find.text('0:20.0 – 1:20.0 (1:00.0)'), findsOneWidget);

      await tester.tap(find.text('Play the part'));
      await tester.tap(find.text('Detect instruments'));
      const part = ClipEntity(
        start: Duration(seconds: 20),
        end: Duration(seconds: 80),
      );
      expect(played, part);
      expect(transcribed, part);
      expect(raw, isNull);

      // Or straight away, the engine hearing the raw mix.
      await tester.tap(find.text('Transcribe raw'));
      expect(raw, part);

      await tester.tap(find.text('Whole recording'));
      await tester.pump();
      expect(find.text('0:00.0 – 1:40.0 (1:40.0)'), findsOneWidget);
    },
  );

  testWidgets(
    'given the waveform '
    'when dragged over '
    'then the dragged part is selected',
    (tester) async {
      await pump(tester);
      final wave = tester.getRect(find.byKey(const ValueKey('waveform')));

      await tester.dragFrom(
        wave.centerLeft + Offset(wave.width * 0.5, 0),
        Offset(wave.width * 0.25, 0),
      );
      await tester.pump();

      await tester.tap(find.text('Detect instruments'));
      expect(transcribed!.start.inSeconds, 50);
      expect(transcribed!.end.inSeconds, closeTo(75, 1));
    },
  );

  testWidgets(
    'given the whole recording selected '
    'when "Choose instruments" is tapped '
    'then the part is handed over to choose its instruments by hand',
    (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('choose-instruments')));
      expect(manual, _recording.whole);
    },
  );
}

import 'package:music_synth/music_synth.dart';
import 'package:music_transcriber/src/ui/player/controllers/mix_track_ids.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_store.dart';
import 'package:music_transcriber/src/ui/project/components/recording_clip_component.dart';

import '../../../../material_app_testing.dart';

const _recording = RecordingEntity(
  id: 'fedcba987654',
  title: 'song',
  duration: Duration(seconds: 100),
  peaks: [0.2, 0.5, 1, 0.5, 0.2],
  url: 'http://s/recording.wav',
);

void main() {
  late ValueNotifier<PlayerStoreState> player;
  late ValueNotifier<ClipEntity> selection;
  var played = 0;
  var analyzed = 0;
  var raw = 0;
  var stems = 0;
  var manual = 0;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialAppTesting(
        builder: (context) => Scaffold(
          body: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: Listenable.merge([player, selection]),
              builder: (context, child) => RecordingClipComponent(
                recording: _recording,
                selection: selection.value,
                player: player.value,
                skipBy: const Duration(seconds: 5),
                onSelect: (a, b) => selection.value = a <= b
                    ? ClipEntity(start: a, end: b)
                    : ClipEntity(start: b, end: a),
                onTogglePlay: () {},
                onStop: () {},
                onSkip: (_) {},
                onSeek: (_) {},
                onPlayClip: () => played++,
                onAnalyze: () => analyzed++,
                onTranscribeRaw: () => raw++,
                onTranscribeStems: () => stems++,
                onChooseInstruments: () => manual++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  PlayerStoreState at(int seconds) => PlayerStoreState.loaded(
    positionFrame: PlayerStoreState.rate * seconds,
    tracks: [
      MixTrackEntity(
        id: MixTrackIds.mix,
        name: '',
        originalUrl: _recording.url,
        source: TrackSourceEnum.original,
      ).withPcm(
        TrackSourceEnum.original,
        Int16List(PlayerStoreState.rate * 2 * 100),
      ),
    ],
  );

  setUp(() {
    played = 0;
    analyzed = 0;
    raw = 0;
    manual = 0;
    player = ValueNotifier(at(0));
    selection = ValueNotifier(_recording.whole);
  });

  testWidgets(
    'given the playhead somewhere '
    'when the part is set to start and end there '
    'then that part is selected, played and analyzed',
    (tester) async {
      await pump(tester);
      expect(find.text('0:00.0 – 1:40.0 (1:40.0)'), findsOneWidget);

      player.value = at(20);
      await tester.pump();
      await tester.tap(find.text('Start here'));
      player.value = at(80);
      await tester.pump();
      await tester.tap(find.text('End here'));
      await tester.pump();
      expect(find.text('0:20.0 – 1:20.0 (1:00.0)'), findsOneWidget);
      expect(
        selection.value,
        const ClipEntity(
          start: Duration(seconds: 20),
          end: Duration(seconds: 80),
        ),
      );

      await tester.tap(find.text('Play the part'));
      await tester.tap(find.text('Detect instruments'));
      expect(played, 1);
      expect(analyzed, 1);
      expect(raw, 0);

      await tester.tap(find.text('Transcribe raw'));
      expect(raw, 1);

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

      expect(selection.value.start.inSeconds, 50);
      expect(selection.value.end.inSeconds, closeTo(75, 1));
    },
  );

  testWidgets(
    'given the whole recording selected '
    'when "Choose instruments" is tapped '
    'then choosing instruments by hand is asked for',
    (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('choose-instruments')));
      expect(manual, 1);
    },
  );

  testWidgets(
    'given the whole recording selected '
    'when "Transcribe Demucs stems" is tapped '
    'then the stems transcription is asked for, without detection',
    (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('transcribe-stems')));
      expect((stems, analyzed), (1, 0));
    },
  );
}

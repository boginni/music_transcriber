import 'package:music_synth/music_synth.dart';
import 'package:sheet_music/sheet_music.dart';
import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter_test/flutter_test.dart' hide TestFailure;
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/history_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_controller.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_store.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_controller.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_store.dart';
import 'package:music_transcriber/src/ui/sheet/controllers/sheet_controller.dart';
import 'package:music_transcriber/src/ui/sheet/controllers/sheet_store.dart';
import 'package:music_transcriber/src/ui/sheet/controllers/sheet_view_store.dart';
import 'package:music_transcriber/src/ui/sheet/controllers/sheet_panel_enum.dart';
import 'package:music_transcriber/src/ui/sheet/controllers/note_naming_enum.dart';

import '../../../fixtures/mocks.dart';
import '../../../fixtures/sheet_fixture.dart';
import '../../../fixtures/transcription_fixture.dart';

void main() {
  late MockTranscriptionRepository repository;
  late MockAudioRepository audio;
  late SheetController controller;
  final shown = sheet();

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockTranscriptionRepository();
    audio = silentAudio();
    when(
      () => repository.openJob(shown.id),
    ).thenAnswer((_) async => Result.success(shown));
    when(
      repository.getSteps,
    ).thenAnswer((_) async => const Result.success(<StepEntity>[]));
    controller = SheetController(
      repository,
      MockDeviceRuntimeRepository(),
      store: SheetStore(),
      viewStore: SheetViewStore(),
      playerController: PlayerController(audio, store: PlayerStore()),
      statusController: ServerStatusController(
        quietServer(),
        store: ServerStatusStore(),
      ),
      scoreController: ScoreViewController(
        store: ScoreViewStore(),
        playback: ScorePlaybackStore(),
      ),
      jobId: shown.id,
    );
  });

  SheetStoreReadyState ready() =>
      controller.store.state as SheetStoreReadyState;

  test(
    'given a saved job '
    'when it is opened '
    'then the sheet is shown with its parts selected and loaded to play',
    () async {
      await controller.init();

      expect(ready().sheet, shown);
      expect(ready().selection, {'piano', 'bass'});
      expect(ready().changed, isFalse);
      final tracks = controller.playerController.store.state.tracks;
      expect(tracks.map((t) => t.id), ['piano', 'bass', 'mix', 'drums']);
      verify(() => audio.synthesize(any())).called(2);
    },
  );

  test(
    'given the server fails '
    'when a job is opened '
    'then the failure is shown and reported',
    () async {
      when(
        () => repository.openJob(shown.id),
      ).thenAnswer((_) async => const Result.failure(TestFailure()));

      await expectLater(controller.load(), throwsA(isA<TestFailure>()));

      expect(controller.store.state, isA<SheetStoreFailureState>());
    },
  );

  test(
    'given parts toggled on the sheet '
    'when re-scoring '
    'then the selection goes in score order with simplify',
    () async {
      when(
        () => repository.rescore(any()),
      ).thenAnswer((_) async => Result.success(shown));
      await controller.init();

      controller
        ..setPart('piano', isSelected: false)
        ..setPart('vocals', isSelected: true)
        ..setPart('piano', isSelected: true)
        ..setSimplify(false);
      expect(ready().changed, isTrue);
      await controller.rescore();

      final params =
          verify(() => repository.rescore(captureAny())).captured.single
              as RescoreParamsEntity;
      expect(params.jobId, shown.id);
      expect(params.partIds, ['piano', 'bass', 'vocals']);
      expect(params.simplify, isFalse);
    },
  );

  test(
    'given a part '
    'when its instrument changes '
    'then it is re-synthesized and the choice saved on the server',
    () async {
      when(
        () => repository.setInstrument(any()),
      ).thenAnswer((_) async => const Result.success());
      await controller.init();
      clearInteractions(audio);

      await controller.setInstrument('piano', 40);

      final piano = controller.playerController.store.state.tracks.first;
      expect(piano.program, 40);
      final synth =
          verify(() => audio.synthesize(captureAny())).captured.single
              as SynthesizeParamsEntity;
      expect(synth.program, 40);
      final saved =
          verify(() => repository.setInstrument(captureAny())).captured.single
              as SetInstrumentParamsEntity;
      expect((saved.partId, saved.program), ('piano', 40));
    },
  );

  test(
    'given an open sheet '
    'when a part is muted in the mixer, then hidden with its eye '
    'then the view knows it is muted and hidden',
    () async {
      await controller.init();

      await controller.setSource('bass', TrackSourceEnum.off);
      controller.setShown('piano', isShown: false);

      final view = controller.viewStore.state;
      expect(view.mutedParts, {'bass'});
      expect(view.hiddenParts, {'piano'});
      expect(view.hiddenOnSheet, {'piano'});
      controller.setHideMuted(true);
      expect(controller.viewStore.state.hiddenOnSheet, {'piano', 'bass'});
    },
  );

  test(
    'given an open sheet '
    'when a step runs, then undo '
    'then each shows the new sheet, undo restoring the parent',
    () async {
      final edited = SheetModel.fromJson({
        ...sheetJson(),
        'history': {
          'current': 2,
          'versions': [
            {
              'id': 1,
              'step': 'transcription',
              'created': 0,
              'parent': null,
              'notes': {},
              'changed': {},
            },
            {
              'id': 2,
              'step': 'remove_doubled',
              'created': 1,
              'parent': 1,
              'notes': {},
              'changed': {'bass': -8},
            },
          ],
        },
      }, baseUrl: 'http://s');
      when(
        () => repository.runStep(shown.id, 'remove_doubled'),
      ).thenAnswer((_) async => Result.success(edited));
      when(
        () => repository.restoreVersion(shown.id, 1),
      ).thenAnswer((_) async => Result.success(shown));
      await controller.init();

      await controller.runStep('remove_doubled');
      expect(ready().sheet.history?.current, 2);

      await controller.undo();
      verify(() => repository.restoreVersion(shown.id, 1)).called(1);
      expect(ready().sheet.history?.current, 1);

      await controller.undo();
      verifyNever(() => repository.restoreVersion(shown.id, 0));
    },
  );

  test(
    'given the view '
    'when zoomed and a panel toggled twice '
    'then the zoom changes and the panel closes again',
    () async {
      final before = controller.viewStore.state.zoom;

      controller
        ..zoomIn()
        ..setPanel(SheetPanelEnum.info);
      expect(controller.viewStore.state.zoom, greaterThan(before));
      expect(controller.viewStore.state.panel, SheetPanelEnum.info);

      controller
        ..resetZoom()
        ..setPanel(SheetPanelEnum.info);
      expect(controller.viewStore.state.zoom, before);
      expect(controller.viewStore.state.panel, isNull);
    },
  );

  test(
    'given a job transcribed before drums were '
    'when its drums are written '
    'then the sheet with a drum part replaces the drums recording track',
    () async {
      final json = sheetJson();
      final withDrums = SheetModel.fromJson({
        ...json,
        'parts': [
          ...(json['parts'] as List),
          {
            'id': 'drums',
            'name': 'Drums',
            'notes': 1,
            'included': true,
            'original': '/files/drums.wav',
            'program': 0,
            'percussion': true,
            'play': [
              [0.0, 0.2, 36],
            ],
          },
        ],
      }, baseUrl: 'http://s');
      when(
        () => repository.transcribeDrums(shown.id),
      ).thenAnswer((_) async => Result.success(withDrums));
      await controller.init();

      await controller.transcribeDrums();

      expect(ready().sheet, withDrums);
      final tracks = controller.playerController.store.state.tracks;
      expect(tracks.map((t) => t.id), ['piano', 'bass', 'drums', 'mix']);
      expect(tracks.firstWhere((t) => t.id == 'drums').percussion, isTrue);
    },
  );

  test(
    'given note names shown as letters '
    'when do re mi is chosen '
    'then the names switch to solfege and stay shown',
    () {
      controller.setNoteNames(true);
      expect(controller.viewStore.state.naming, NoteNamingEnum.letters);

      controller.setNaming(NoteNamingEnum.solfege);

      expect(controller.viewStore.state.naming, NoteNamingEnum.solfege);
      expect(controller.viewStore.state.noteNames, isTrue);
    },
  );

  test(
    'given a sheet playing in its third bar '
    'when jumping back and forward by bars '
    'then the playhead lands on bar lines, never before the start',
    () async {
      when(() => audio.synthesize(any())).thenAnswer(
        (_) async => Result.success(Int16List(44100 * 2 * 10)),
      );
      await controller.init();
      final player = controller.playerController;
      Duration position() => player.store.state.position;

      player.seek(const Duration(milliseconds: 4200));
      controller.skipBars(-1);
      expect(position(), const Duration(milliseconds: 1500));

      controller
        ..skipBars(1)
        ..skipBars(1);
      expect(position(), const Duration(milliseconds: 5500));

      player.seek(const Duration(milliseconds: 300));
      controller.skipBars(-1);
      expect(position(), Duration.zero);
    },
  );

  test(
    'given an opened sheet with names in the app language '
    'when do re mi is shown, a part hidden and the zoom raised '
    'then the score view gets them all',
    () async {
      await controller.init(
        letterNames: const ['C', 'D', 'E', 'F', 'G', 'A', 'B'],
        solfegeNames: const ['Dó', 'Ré', 'Mi', 'Fá', 'Sol', 'Lá', 'Si'],
      );
      final partId = shown.parts.first.id;

      controller
        ..setNoteNames(true)
        ..setNaming(NoteNamingEnum.solfege)
        ..setShown(partId, isShown: false)
        ..zoomIn();

      final score = controller.scoreController.store;
      expect(score.options.noteNames?.first, 'Dó');
      expect(score.options.hiddenParts, contains(partId));
      expect(
        score.options.staffSpace,
        greaterThan(SheetViewStoreState.baseStaffSpace),
      );
    },
  );

  test(
    'given an opened sheet '
    'when the tempo is nudged, typed, typed wrong, typed too fast and reset '
    'then it plays at exactly those BPMs, ignores the wrong one, stays within '
    'the limits and comes back to the original speed',
    () async {
      await controller.init();
      final timing = shown.timing;
      int bpm() => timing.bpmAt(controller.playerController.store.state.speed);
      final original = bpm();

      await controller.nudgeTempo(-1);
      expect(bpm(), original - 1);

      await controller.setTypedTempo(' 72 ');
      expect(bpm(), 72);

      await controller.setTypedTempo('fast');
      expect(bpm(), 72);

      await controller.setTypedTempo('1000');
      expect(bpm(), maxPlaybackBpm);

      await controller.resetTempo();
      expect(controller.playerController.store.state.speed, 1);
    },
  );
}

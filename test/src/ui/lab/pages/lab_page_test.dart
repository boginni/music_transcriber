import 'package:music_synth/music_synth.dart';
import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/dto/entities/lab/lab_cut_op_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/lab/lab_cut_status_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/lab/lab_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/model_size_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/project_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import 'package:music_transcriber/src/domain/repositories/lab_repository.dart';
import 'package:music_transcriber/src/ui/lab/components/lab_cut_card_component.dart';
import 'package:music_transcriber/src/ui/lab/components/lab_preset_enum.dart';
import 'package:music_transcriber/src/ui/lab/controllers/lab_controller.dart';
import 'package:music_transcriber/src/ui/lab/controllers/lab_store.dart';
import 'package:music_transcriber/src/ui/lab/pages/lab_page.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_controller.dart';
import 'package:music_transcriber/src/ui/player/controllers/player_store.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_controller.dart';
import 'package:music_transcriber/src/ui/server_status/controllers/server_status_store.dart';

import '../../../../material_app_testing.dart';
import '../../../fixtures/mocks.dart';

class FakeLabRepository implements LabRepository {
  LabExperimentEntity? experiment;
  CreateLabExperimentParamsEntity? created;
  final ratings = <(String, int?, String?)>[];
  int runs = 0;

  LabExperimentSummaryEntity get _summary => LabExperimentSummaryEntity(
    id: experiment!.id,
    name: experiment!.name,
    projectTitle: experiment!.projectTitle,
    start: experiment!.start,
    end: experiment!.end,
    isolator: experiment!.isolator,
    created: DateTime(2026, 12, 3),
    cuts: experiment!.cuts.length,
    done: experiment!.cuts.where((c) => c.url != null).length,
    rated: experiment!.cuts.where((c) => c.rating > 0).length,
  );

  LabExperimentEntity _with(List<LabCutEntity> cuts) => LabExperimentEntity(
    id: 'e1',
    name: experiment?.name ?? 'Vacant 0–60 s',
    projectId: 'p1',
    projectTitle: 'Vacant',
    start: Duration.zero,
    end: const Duration(seconds: 60),
    isolator: ModelSizeEnum.large,
    clipUrl: 'http://s/lab/e1/files/clip.wav',
    cuts: cuts,
  );

  @override
  Future<Result<List<LabExperimentSummaryEntity>>> getExperiments() async =>
      Result.success([if (experiment != null) _summary]);

  @override
  Future<Result<LabExperimentEntity>> getExperiment(String id) async =>
      Result.success(experiment);

  @override
  Future<Result<LabExperimentEntity>> createExperiment(
    CreateLabExperimentParamsEntity params,
  ) async {
    created = params;
    experiment = _with([
      for (final (i, d) in params.descriptions.indexed)
        LabCutEntity(
          id: 'c$i',
          description: d,
          status: LabCutStatusEnum.pending,
        ),
    ]);
    return Result.success(experiment);
  }

  @override
  Future<Result<LabExperimentEntity>> run(String id) async {
    runs++;
    experiment = _with([
      for (final c in experiment!.cuts)
        LabCutEntity(
          id: c.id,
          description: c.description,
          parent: c.parent,
          op: c.op,
          status: LabCutStatusEnum.done,
          url: 'http://s/lab/e1/files/${c.id}.wav',
          took: const Duration(seconds: 12),
          metrics: LabCutMetricsEntity(
            levelDb: -6,
            bands: const [20, 30, 40, 10],
            closestId: 'c0',
            closestDescription: 'electric bass',
            closestCorrelation: c.id == 'c0' ? 0.5 : 0.99,
          ),
        ),
    ]);
    return Result.success(experiment);
  }

  @override
  Future<Result<LabExperimentEntity>> rateCut(
    String id,
    String cutId, {
    int? rating,
    String? notes,
  }) async {
    ratings.add((cutId, rating, notes));
    experiment = _with([
      for (final c in experiment!.cuts)
        c.id != cutId
            ? c
            : LabCutEntity(
                id: c.id,
                description: c.description,
                status: c.status,
                url: c.url,
                metrics: c.metrics,
                rating: rating ?? c.rating,
                notes: notes ?? c.notes,
              ),
    ]);
    return Result.success(experiment);
  }

  @override
  Future<Result<LabExperimentEntity>> addCuts(
    String id,
    List<String> descriptions, {
    String? parent,
    LabCutOpEnum op = LabCutOpEnum.sam,
  }) async {
    final n = experiment!.cuts.length;
    experiment = _with([
      ...experiment!.cuts,
      for (final (i, d)
          in (op == LabCutOpEnum.removeDrums ? const ['drums'] : descriptions)
              .indexed)
        LabCutEntity(
          id: 'n${n + i}',
          description: d,
          status: LabCutStatusEnum.pending,
          parent: parent,
          op: op,
        ),
    ]);
    return Result.success(experiment);
  }

  @override
  Future<Result<LabExperimentEntity>> deleteCut(String id, String cutId) async {
    experiment = _with([
      for (final c in experiment!.cuts)
        if (c.id != cutId) c,
    ]);
    return Result.success(experiment);
  }

  @override
  Future<Result<LabExperimentEntity>> renameExperiment(
    String id,
    String name,
  ) async => Result.success(experiment);

  @override
  Future<Result<void>> deleteExperiment(String id) async {
    experiment = null;
    return const Result.success(null);
  }
}

void main() {
  late FakeLabRepository lab;
  late MockTranscriptionRepository transcription;
  late MockAudioRepository audio;
  late LabController controller;

  setUpAll(registerFallbacks);

  LabController controllerFor({String? experimentId}) {
    final server = quietServer();
    return LabController(
      lab,
      transcription,
      server,
      store: LabStore(),
      playerController: PlayerController(audio, store: PlayerStore()),
      statusController: ServerStatusController(
        server,
        store: ServerStatusStore(),
      ),
      experimentId: experimentId,
    );
  }

  setUp(() {
    lab = FakeLabRepository();
    transcription = MockTranscriptionRepository();
    audio = silentAudio();
    when(transcription.getProjects).thenAnswer(
      (_) async => Result.success([
        ProjectSummaryEntity(
          id: 'p1',
          title: 'Vacant',
          created: DateTime(2026, 12, 1),
          duration: const Duration(minutes: 4),
          clips: 1,
          analyses: 0,
          transcriptions: 0,
        ),
      ]),
    );
    when(() => audio.loadRecording(any())).thenAnswer(
      (_) async => Result.success(Int16List(44100 * 2 * 4)),
    );
    controller = controllerFor();
  });

  String heard() => (controller.store.state as LabStoreSuccessState).heardId;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialAppTesting(
        builder: (context) => LabPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'given a project '
    'when an experiment is made from a preset, extracted, and its cuts '
    'heard and rated '
    'then only the one heard plays, copies are flagged, and ratings and '
    'notes are saved',
    (tester) async {
      await pump(tester);
      expect(
        find.text('No experiments yet: make one from a clip of a project.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('lab-new')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preset-guitar')));
      await tester.tap(
        find.byKey(const ValueKey('preset-guitar')),
      ); // no repeats
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('lab-start')), '12.5');
      await tester.tap(find.byKey(const ValueKey('lab-create')));
      await tester.pumpAndSettle();

      expect(lab.created!.descriptions, LabPresetEnum.guitar.descriptions);
      expect(lab.created!.start, const Duration(milliseconds: 12500));
      expect(lab.created!.end, const Duration(milliseconds: 72500));
      expect(find.byType(LabCutCardComponent), findsNWidgets(6));
      expect(find.text('Not extracted yet'), findsNWidgets(6));

      await tester.tap(find.byKey(const ValueKey('lab-run')));
      await tester.pumpAndSettle();
      expect(lab.runs, 1);
      expect(find.text('≈ electric bass (0.99)'), findsWidgets);
      expect(find.text('≈ electric bass (0.50)'), findsOneWidget);

      final player = controller.playerController.store;
      String playing() => player.state.tracks
          .where((t) => t.source == TrackSourceEnum.original)
          .single
          .id;
      expect(playing(), LabStoreSuccessState.clipId);
      await tester.tap(find.byKey(const ValueKey('hear-c1')));
      await tester.pump();
      expect(playing(), 'c1');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(playing(), 'c2');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
      await tester.pumpAndSettle();
      expect(lab.ratings.last, ('c2', 4, null));

      await tester.tap(find.byKey(const ValueKey('star-c1-5')));
      await tester.pumpAndSettle();
      expect(lab.ratings.last, ('c1', 5, null));
      await tester.tap(find.byKey(const ValueKey('star-c1-5')));
      await tester.pumpAndSettle();
      expect(lab.ratings.last, ('c1', 0, null));

      final notes = find.descendant(
        of: find.byKey(const ValueKey('notes-c1')),
        matching: find.byType(EditableText),
      );
      await tester.enterText(notes, 'crunch, little bass');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(lab.ratings.last, ('c1', null, 'crunch, little bass'));
      expect(find.text('1/1'), findsNothing);
      expect(find.textContaining('6/6 extracted · 1 rated'), findsOneWidget);
    },
  );

  testWidgets(
    'given an experiment '
    'when descriptions are added '
    'then they wait to be extracted',
    (tester) async {
      await lab.createExperiment(
        const CreateLabExperimentParamsEntity(
          projectId: 'p1',
          start: Duration.zero,
          end: Duration(seconds: 60),
          isolator: ModelSizeEnum.large,
          descriptions: ['violin'],
        ),
      );
      await lab.run('e1');
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('experiment-e1')));
      await tester.pumpAndSettle();
      expect(find.text('Extract 0 pending'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lab-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preset-roles')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('lab-add-confirm')));
      await tester.pumpAndSettle();

      expect(
        find.text('Extract ${LabPresetEnum.roles.descriptions.length} pending'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'given an extracted experiment '
    'when the drums are removed from the clip and SAM cuts that '
    'then the new cuts hang under their source, and A/B goes down the tree',
    (tester) async {
      await lab.createExperiment(
        const CreateLabExperimentParamsEntity(
          projectId: 'p1',
          start: Duration.zero,
          end: Duration(seconds: 60),
          isolator: ModelSizeEnum.large,
          descriptions: ['violin'],
        ),
      );
      await lab.run('e1');
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('experiment-e1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('lab-remove-drums')));
      await tester.pumpAndSettle();
      expect(find.text('Without drums (Demucs)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lab-run')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('derive-n1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('derive-sam')));
      await tester.pumpAndSettle();
      expect(find.text('From: Without drums (Demucs)'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('lab-descriptions')),
        'metal guitar',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('lab-add-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lab-run')));
      await tester.pumpAndSettle();

      final guitar = lab.experiment!.cuts.last;
      expect((guitar.description, guitar.parent), ('metal guitar', 'n1'));
      expect(
        lab.experiment!.tree.map((e) => (e.cut.id, e.depth)),
        [('c0', 0), ('n1', 0), ('n2', 1)],
      );
      final x = tester.getTopLeft(find.byKey(const ValueKey('hear-n2'))).dx;
      final parentX = tester
          .getTopLeft(find.byKey(const ValueKey('hear-n1')))
          .dx;
      expect(x, greaterThan(parentX));

      for (final id in ['c0', 'n1', 'n2', LabStoreSuccessState.clipId]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(heard(), id);
      }
    },
  );

  testWidgets(
    'given a link to an experiment '
    'when the lab opens '
    'then that experiment is shown',
    (tester) async {
      await lab.createExperiment(
        const CreateLabExperimentParamsEntity(
          projectId: 'p1',
          start: Duration.zero,
          end: Duration(seconds: 60),
          isolator: ModelSizeEnum.large,
          descriptions: ['violin'],
        ),
      );
      controller = controllerFor(experimentId: 'e1');

      await pump(tester);

      expect(find.byKey(const ValueKey('cut-c0')), findsOneWidget);
      expect(find.text('Extract 1 pending'), findsOneWidget);
    },
  );
}

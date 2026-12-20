import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import 'lab_cut_notes_store.dart';
import 'new_experiment_store.dart';

class LabStore extends ChangeNotifier
    implements ValueListenable<LabStoreState> {
  final keys = FocusNode(debugLabel: 'lab-keys');

  final newExperiment = NewExperimentStore();

  final addDescriptions = TextEditingController();

  final _notes = <String, LabCutNotesStore>{};

  LabStoreState _state = LabStoreState.initial();

  LabStoreState get state => _state;

  set state(LabStoreState value) {
    _state = value;

    if (value case LabStoreSuccessState(:final openExperiment?)) {
      for (final cut in openExperiment.cuts) {
        (_notes[cut.id] ??= LabCutNotesStore(cut.notes)).show(cut.notes);
      }
    }

    notifyListeners();
  }

  @override
  LabStoreState get value => _state;

  LabCutNotesStore notesOf(String cutId) =>
      _notes[cutId] ??= LabCutNotesStore('');

  @override
  void dispose() {
    keys.dispose();
    newExperiment.dispose();
    addDescriptions.dispose();

    for (final notes in _notes.values) {
      notes.dispose();
    }

    super.dispose();
  }
}

sealed class LabStoreState {
  const LabStoreState();

  factory LabStoreState.initial() = LabStoreInitialState;

  factory LabStoreState.loading() = LabStoreLoadingState;

  factory LabStoreState.failure(Failure failure) = LabStoreFailureState;

  factory LabStoreState.success({
    required List<LabExperimentSummaryEntity> experiments,
    required List<ProjectSummaryEntity> projects,
    LabExperimentEntity? openExperiment,
    String heardId,
    bool running,
    bool cancelling,
    Failure? failure,
  }) = LabStoreSuccessState;
}

class LabStoreInitialState extends LabStoreState {
  const LabStoreInitialState();
}

class LabStoreLoadingState extends LabStoreState {
  const LabStoreLoadingState();
}

class LabStoreFailureState extends LabStoreState {
  const LabStoreFailureState(this.failure);

  final Failure failure;
}

class LabStoreSuccessState extends LabStoreState {
  const LabStoreSuccessState({
    required this.experiments,
    required this.projects,
    this.openExperiment,
    this.heardId = clipId,
    this.running = false,
    this.cancelling = false,
    this.failure,
  });

  static const clipId = 'clip';

  final List<LabExperimentSummaryEntity> experiments;
  final List<ProjectSummaryEntity> projects;
  final LabExperimentEntity? openExperiment;
  final String heardId;
  final bool running;
  final bool cancelling;
  final Failure? failure;

  LabCutEntity? get heardCut =>
      openExperiment?.cuts.where((c) => c.id == heardId).firstOrNull;

  List<String> get audibleIds {
    final branches = openExperiment?.tree ?? const <LabCutBranchEntity>[];
    final audibleBranches = branches.where((branch) => branch.cut.url != null);

    return [
      clipId,
      for (final branch in audibleBranches) branch.cut.id,
    ];
  }

  LabStoreSuccessState copyWith({
    List<LabExperimentSummaryEntity>? experiments,
    List<ProjectSummaryEntity>? projects,
    LabExperimentEntity? Function()? openExperiment,
    String? heardId,
    bool? running,
    bool? cancelling,
    Failure? Function()? failure,
  }) {
    return LabStoreSuccessState(
      experiments: experiments ?? this.experiments,
      projects: projects ?? this.projects,
      openExperiment: openExperiment == null
          ? this.openExperiment
          : openExperiment(),
      heardId: heardId ?? this.heardId,
      running: running ?? this.running,
      cancelling: cancelling ?? this.cancelling,
      failure: failure == null ? this.failure : failure(),
    );
  }
}

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';

class LabStore extends ChangeNotifier
    implements ValueListenable<LabStoreState> {
  LabStoreState _state = LabStoreState.loading();

  LabStoreState get state => _state;

  set state(LabStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  LabStoreState get value => _state;
}

sealed class LabStoreState {
  const LabStoreState();

  factory LabStoreState.loading() = LabStoreLoadingState;

  factory LabStoreState.failure(Failure failure) = LabStoreFailureState;

  factory LabStoreState.ready({
    required List<LabExperimentSummaryEntity> experiments,
    required List<ProjectSummaryEntity> projects,
    LabExperimentEntity? open,
    String heard,
    bool running,
    bool cancelling,
    Failure? failure,
  }) = LabStoreReadyState;
}

class LabStoreLoadingState extends LabStoreState {
  const LabStoreLoadingState();
}

class LabStoreFailureState extends LabStoreState {
  const LabStoreFailureState(this.failure);

  final Failure failure;
}

class LabStoreReadyState extends LabStoreState {
  const LabStoreReadyState({
    required this.experiments,
    required this.projects,
    this.open,
    this.heard = clipId,
    this.running = false,
    this.cancelling = false,
    this.failure,
  });

  static const clipId = 'clip';

  final List<LabExperimentSummaryEntity> experiments;
  final List<ProjectSummaryEntity> projects;
  final LabExperimentEntity? open;
  final String heard;
  final bool running;
  final bool cancelling;
  final Failure? failure;

  LabCutEntity? get heardCut =>
      open?.cuts.where((c) => c.id == heard).firstOrNull;

  List<String> get audibleIds => [
    clipId,
    for (final (cut, _) in open?.tree ?? const <(LabCutEntity, int)>[])
      if (cut.url != null) cut.id,
  ];

  LabStoreReadyState copyWith({
    List<LabExperimentSummaryEntity>? experiments,
    List<ProjectSummaryEntity>? projects,
    LabExperimentEntity? Function()? open,
    String? heard,
    bool? running,
    bool? cancelling,
    Failure? Function()? failure,
  }) {
    return LabStoreReadyState(
      experiments: experiments ?? this.experiments,
      projects: projects ?? this.projects,
      open: open == null ? this.open : open(),
      heard: heard ?? this.heard,
      running: running ?? this.running,
      cancelling: cancelling ?? this.cancelling,
      failure: failure == null ? this.failure : failure(),
    );
  }
}

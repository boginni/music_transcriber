import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';

class AnalysisStore extends ChangeNotifier
    implements ValueListenable<AnalysisStoreState> {
  AnalysisStoreState _state = AnalysisStoreState.initial();

  AnalysisStoreState get state => _state;

  set state(AnalysisStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  AnalysisStoreState get value => _state;
}

sealed class AnalysisStoreState {
  const AnalysisStoreState();

  factory AnalysisStoreState.initial() = AnalysisStoreInitialState;

  factory AnalysisStoreState.loading() = AnalysisStoreLoadingState;

  factory AnalysisStoreState.invalidParams() = AnalysisStoreInvalidParamsState;

  factory AnalysisStoreState.failure(Failure failure) =
      AnalysisStoreFailureState;

  factory AnalysisStoreState.setup({
    required ProjectEntity project,
    required ClipEntity range,
    required ModelSizeEnum detector,
  }) = AnalysisStoreSetupState;

  factory AnalysisStoreState.detecting(
    AnalysisStoreSetupState setup, {
    bool cancelling,
  }) = AnalysisStoreDetectingState;

  factory AnalysisStoreState.busy(
    AnalysisStoreSetupState setup, {
    required String task,
    bool cancelling,
  }) = AnalysisStoreBusyState;
}

class AnalysisStoreInitialState extends AnalysisStoreState {
  const AnalysisStoreInitialState();
}

class AnalysisStoreLoadingState extends AnalysisStoreState {
  const AnalysisStoreLoadingState();
}

class AnalysisStoreInvalidParamsState extends AnalysisStoreState {
  const AnalysisStoreInvalidParamsState();
}

class AnalysisStoreFailureState extends AnalysisStoreState {
  const AnalysisStoreFailureState(this.failure);

  final Failure failure;
}

class AnalysisStoreSetupState extends AnalysisStoreState {
  const AnalysisStoreSetupState({
    required this.project,
    required this.range,
    required this.detector,
  });

  final ProjectEntity project;
  final ClipEntity range;
  final ModelSizeEnum detector;

  List<AnalysisSummaryEntity> get previous => project.analysesOfRange(range);
}

class AnalysisStoreDetectingState extends AnalysisStoreState {
  const AnalysisStoreDetectingState(this.setup, {this.cancelling = false});

  final AnalysisStoreSetupState setup;
  final bool cancelling;
}

// Another GPU task was running, so the server refused this one.
class AnalysisStoreBusyState extends AnalysisStoreState {
  const AnalysisStoreBusyState(
    this.setup, {
    required this.task,
    this.cancelling = false,
  });

  final AnalysisStoreSetupState setup;
  final String task;
  final bool cancelling;
}

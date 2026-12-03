import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';

/// What the transcribe page shows: the projects, a project, work in
/// progress, a failure, or a sheet.
class TranscribeStore extends ChangeNotifier
    implements ValueListenable<TranscribeState> {
  TranscribeState _state = TranscribeState.idle();

  TranscribeState get state => _state;

  set state(TranscribeState value) {
    _state = value;
    notifyListeners();
  }

  @override
  TranscribeState get value => _state;

  bool _cancelling = false;

  /// The running analysis / transcription was asked to stop.
  bool get cancelling => _cancelling;

  set cancelling(bool value) {
    _cancelling = value;
    notifyListeners();
  }

  /// The sheet on screen, if any.
  SheetEntity? get sheet => switch (_state) {
    TranscribeReadyState(:final sheet) => sheet,
    _ => null,
  };

  bool get isBusy =>
      _state is TranscribeTranscribingState ||
      _state is TranscribeOpeningState ||
      _state is TranscribeDetectingState ||
      _state is TranscribeLoadingSheetState;
}

sealed class TranscribeState {
  const TranscribeState();

  factory TranscribeState.idle() = TranscribeIdleState;

  factory TranscribeState.transcribing(
    String title,
    TranscriptionOptionsEntity options,
  ) = TranscribeTranscribingState;

  factory TranscribeState.opening(String title) = TranscribeOpeningState;

  factory TranscribeState.project(ClipChoice choice) = TranscribeProjectState;

  factory TranscribeState.detecting(String title) = TranscribeDetectingState;

  factory TranscribeState.choosing(
    ClipChoice choice,
    ProjectClipEntity clip,
    InstrumentDetectionEntity detection, {
    required SeparationMode separation,
    required Set<String> initial,
  }) = TranscribeChoosingState;

  factory TranscribeState.analyzeSetup(
    ClipChoice choice,
    List<AnalysisSummaryEntity> previous,
  ) = TranscribeAnalyzeSetupState;

  factory TranscribeState.setup(
    ClipChoice choice, {
    required SeparationMode separation,
    required TranscribeState back,
    List<DetectedInstrumentEntity> instruments,
    InstrumentDetectionEntity? detection,
    ProjectClipEntity? clip,
  }) = TranscribeSetupState;

  factory TranscribeState.loadingSheet() = TranscribeLoadingSheetState;

  factory TranscribeState.failure(Failure failure) = TranscribeFailureState;

  factory TranscribeState.ready(SheetEntity sheet) = TranscribeReadyState;
}

class TranscribeIdleState extends TranscribeState {
  const TranscribeIdleState();
}

/// The AI models are running (minutes).
class TranscribeTranscribingState extends TranscribeState {
  const TranscribeTranscribingState(this.title, this.options);

  final String title;
  final TranscriptionOptionsEntity options;
}

/// An open project and the part of its recording selected.
class ClipChoice {
  const ClipChoice(this.project, this.clip);

  final ProjectEntity project;
  final ClipEntity clip;

  RecordingEntity get recording => project.recording;
}

/// Uploading and decoding a recording, or loading a project (seconds, no
/// AI).
class TranscribeOpeningState extends TranscribeState {
  const TranscribeOpeningState(this.title);

  final String title;
}

/// A project: its waveform to select a part of, and its clips with their
/// analyses and transcriptions.
class TranscribeProjectState extends TranscribeState {
  const TranscribeProjectState(this.choice);

  final ClipChoice choice;
}

/// Analyzing the chosen part (seconds).
class TranscribeDetectingState extends TranscribeState {
  const TranscribeDetectingState(this.title);

  final String title;
}

/// A clip is analyzed: the user confirms or changes how to transcribe it
/// (separation and instruments).
class TranscribeChoosingState extends TranscribeState {
  const TranscribeChoosingState(
    this.choice,
    this.clip,
    this.detection, {
    required this.separation,
    required this.initial,
  });

  final ClipChoice choice;

  /// The clip analyzed.
  final ProjectClipEntity clip;
  final InstrumentDetectionEntity detection;

  /// Selected to begin with (the recommendation's).
  final SeparationMode separation;

  /// Instruments ticked to begin with.
  final Set<String> initial;
}

/// Before analyzing the selected part: which detector listens, or one of
/// the part's earlier analyses to use instead.
class TranscribeAnalyzeSetupState extends TranscribeState {
  const TranscribeAnalyzeSetupState(this.choice, this.previous);

  final ClipChoice choice;

  /// Analyses already made of the part, newest first.
  final List<AnalysisSummaryEntity> previous;
}

/// Before transcribing: which models, fast mode and, isolating, how each
/// instrument is labelled.
class TranscribeSetupState extends TranscribeState {
  const TranscribeSetupState(
    this.choice, {
    required this.separation,
    required this.back,
    this.instruments = const [],
    this.detection,
    this.clip,
  });

  /// `choice.clip` is the part to transcribe.
  final ClipChoice choice;
  final SeparationMode separation;

  /// Where "back" goes (the project, or choosing instruments).
  final TranscribeState back;

  /// Chosen from the analysis, most present first (empty: transcribing
  /// the raw part right away).
  final List<DetectedInstrumentEntity> instruments;

  /// The analysis it follows, if any.
  final InstrumentDetectionEntity? detection;

  /// The part as a saved clip (null: saved when starting).
  final ProjectClipEntity? clip;

  bool get isolating => separation == SeparationMode.instruments;
}

/// Reopening or re-scoring: no AI, seconds.
class TranscribeLoadingSheetState extends TranscribeState {
  const TranscribeLoadingSheetState();
}

class TranscribeFailureState extends TranscribeState {
  const TranscribeFailureState(this.failure);

  final Failure failure;
}

class TranscribeReadyState extends TranscribeState {
  const TranscribeReadyState(this.sheet);

  final SheetEntity sheet;
}

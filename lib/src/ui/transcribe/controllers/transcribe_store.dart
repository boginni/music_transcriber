import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';

/// What the transcribe page shows: nothing yet, work in progress, a failure,
/// or a sheet.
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

  factory TranscribeState.clipping(ClipChoice choice) = TranscribeClippingState;

  factory TranscribeState.detecting(String title) = TranscribeDetectingState;

  factory TranscribeState.choosing(
    ClipChoice choice,
    InstrumentDetectionEntity detection, {
    required SeparationMode separation,
    required Set<String> initial,
  }) = TranscribeChoosingState;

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

/// An opened recording and the part of it chosen to transcribe.
class ClipChoice {
  const ClipChoice(this.recording, this.clip, {this.previous});

  final RecordingEntity recording;
  final ClipEntity clip;

  /// The sheet shown before, back on cancel.
  final SheetEntity? previous;
}

/// Uploading and decoding a recording (seconds, no AI).
class TranscribeOpeningState extends TranscribeState {
  const TranscribeOpeningState(this.title);

  final String title;
}

/// The user picks the part of the recording to transcribe.
class TranscribeClippingState extends TranscribeState {
  const TranscribeClippingState(this.choice);

  final ClipChoice choice;
}

/// Analyzing the chosen part (seconds).
class TranscribeDetectingState extends TranscribeState {
  const TranscribeDetectingState(this.title);

  final String title;
}

/// The part is analyzed: the user confirms or changes how to transcribe it
/// (separation and instruments).
class TranscribeChoosingState extends TranscribeState {
  const TranscribeChoosingState(
    this.choice,
    this.detection, {
    required this.separation,
    required this.initial,
  });

  final ClipChoice choice;
  final InstrumentDetectionEntity detection;

  /// Selected to begin with (the recommendation's).
  final SeparationMode separation;

  /// Instruments ticked to begin with.
  final Set<String> initial;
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

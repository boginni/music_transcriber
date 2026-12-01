import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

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

  /// The sheet on screen, if any.
  SheetEntity? get sheet => switch (_state) {
    TranscribeReadyState(:final sheet) => sheet,
    _ => null,
  };

  bool get isBusy =>
      _state is TranscribeTranscribingState ||
      _state is TranscribeLoadingSheetState;
}

sealed class TranscribeState {
  const TranscribeState();

  factory TranscribeState.idle() = TranscribeIdleState;

  factory TranscribeState.transcribing(
    String title,
    TranscriptionOptionsEntity options,
  ) = TranscribeTranscribingState;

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

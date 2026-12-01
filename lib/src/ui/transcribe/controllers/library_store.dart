import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/transcription_job_entity.dart';

/// The saved transcriptions on the server.
class LibraryStore extends ChangeNotifier
    implements ValueListenable<LibraryState> {
  LibraryState _state = LibraryState.initial();

  LibraryState get state => _state;

  set state(LibraryState value) {
    _state = value;
    notifyListeners();
  }

  @override
  LibraryState get value => _state;
}

sealed class LibraryState {
  const LibraryState();

  factory LibraryState.initial() = LibraryInitialState;

  factory LibraryState.loading() = LibraryLoadingState;

  factory LibraryState.failure(Failure failure) = LibraryFailureState;

  factory LibraryState.empty() = LibraryEmptyState;

  factory LibraryState.success(List<TranscriptionJobEntity> jobs) =
      LibrarySuccessState;
}

class LibraryInitialState extends LibraryState {
  const LibraryInitialState();
}

class LibraryLoadingState extends LibraryState {
  const LibraryLoadingState();
}

class LibraryFailureState extends LibraryState {
  const LibraryFailureState(this.failure);

  final Failure failure;
}

class LibraryEmptyState extends LibraryState {
  const LibraryEmptyState();
}

class LibrarySuccessState extends LibraryState {
  const LibrarySuccessState(this.jobs);

  final List<TranscriptionJobEntity> jobs;
}

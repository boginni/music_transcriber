import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';

class ProjectStore extends ChangeNotifier
    implements ValueListenable<ProjectStoreState> {
  ProjectStoreState _state = ProjectStoreState.initial();

  ProjectStoreState get state => _state;

  set state(ProjectStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  ProjectStoreState get value => _state;
}

sealed class ProjectStoreState {
  const ProjectStoreState();

  factory ProjectStoreState.initial() = ProjectStoreInitialState;

  factory ProjectStoreState.loading() = ProjectStoreLoadingState;

  factory ProjectStoreState.invalidParams() = ProjectStoreInvalidParamsState;

  factory ProjectStoreState.failure(Failure failure) = ProjectStoreFailureState;

  factory ProjectStoreState.success(
    ProjectEntity project,
    ClipEntity selection,
  ) = ProjectStoreSuccessState;
}

class ProjectStoreInitialState extends ProjectStoreState {
  const ProjectStoreInitialState();
}

class ProjectStoreLoadingState extends ProjectStoreState {
  const ProjectStoreLoadingState();
}

class ProjectStoreInvalidParamsState extends ProjectStoreState {
  const ProjectStoreInvalidParamsState();
}

class ProjectStoreFailureState extends ProjectStoreState {
  const ProjectStoreFailureState(this.failure);

  final Failure failure;
}

class ProjectStoreSuccessState extends ProjectStoreState {
  const ProjectStoreSuccessState(this.project, this.selection);

  final ProjectEntity project;
  final ClipEntity selection;
}

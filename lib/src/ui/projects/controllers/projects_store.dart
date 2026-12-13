import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';

class ProjectsStore extends ChangeNotifier
    implements ValueListenable<ProjectsStoreState> {
  ProjectsStoreState _state = ProjectsStoreState.initial();

  ProjectsStoreState get state => _state;

  set state(ProjectsStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  ProjectsStoreState get value => _state;
}

sealed class ProjectsStoreState {
  const ProjectsStoreState();

  factory ProjectsStoreState.initial() = ProjectsStoreInitialState;

  factory ProjectsStoreState.loading() = ProjectsStoreLoadingState;

  factory ProjectsStoreState.failure(Failure failure) =
      ProjectsStoreFailureState;

  factory ProjectsStoreState.empty() = ProjectsStoreEmptyState;

  factory ProjectsStoreState.success(List<ProjectSummaryEntity> projects) =
      ProjectsStoreSuccessState;

  factory ProjectsStoreState.creating(String title) =
      ProjectsStoreCreatingState;
}

class ProjectsStoreInitialState extends ProjectsStoreState {
  const ProjectsStoreInitialState();
}

class ProjectsStoreLoadingState extends ProjectsStoreState {
  const ProjectsStoreLoadingState();
}

class ProjectsStoreFailureState extends ProjectsStoreState {
  const ProjectsStoreFailureState(this.failure);

  final Failure failure;
}

class ProjectsStoreEmptyState extends ProjectsStoreState {
  const ProjectsStoreEmptyState();
}

class ProjectsStoreSuccessState extends ProjectsStoreState {
  const ProjectsStoreSuccessState(this.projects);

  final List<ProjectSummaryEntity> projects;
}

class ProjectsStoreCreatingState extends ProjectsStoreLoadingState {
  const ProjectsStoreCreatingState(this.title);

  final String title;
}

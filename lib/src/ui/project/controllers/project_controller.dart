import 'dart:math' as math;

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/failures/route_failures.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../player/controllers/player_controller.dart';
import '../../server_status/controllers/server_status_controller.dart';
import 'project_store.dart';

/// The shortest [Duration] the server accepts as a clip.
const _minClipLength = Duration(seconds: 2);

class ProjectController {
  final TranscriptionRepository repository;
  final ProjectStore store;
  final PlayerController playerController;
  final ServerStatusController statusController;
  final String? projectId;
  final ClipEntity? initialSelection;

  const ProjectController(
    this.repository, {
    required this.store,
    required this.playerController,
    required this.statusController,
    required this.projectId,
    required this.initialSelection,
  });

  Future<void> init() async {
    statusController.connect();
    await load();
  }

  void dispose() {
    playerController.dispose();
    statusController.disconnect();
  }

  Future<void> load() async {
    final id = projectId;

    if (id == null) {
      store.state = ProjectStoreState.failure(
        const InvalidRouteParamsFailure(),
      );
      return;
    }

    final previousState = store.state;

    if (previousState is! ProjectStoreSuccessState) {
      store.state = ProjectStoreState.loading();
    }

    final result = await repository.getProject(id);

    if (result.isFailure) {
      store.state = ProjectStoreState.failure(result.failure);
      result.failure.throwError();
    }

    final project = result.success;

    store.state = ProjectStoreState.success(
      project,
      switch (previousState) {
        ProjectStoreSuccessState(:final selection) => selection,
        _ => _clipWithin(initialSelection, project) ?? project.recording.whole,
      },
    );

    if (previousState is! ProjectStoreSuccessState) {
      await playerController.loadRecording(project.url);
    }
  }

  void select(ClipEntity clip) {
    final state = store.state;

    if (state is ProjectStoreSuccessState) {
      playerController.pause();
      store.state = ProjectStoreState.success(state.project, clip);
    }
  }

  void selectBetween(Duration dragStart, Duration dragEnd) {
    final state = store.state;

    if (state is! ProjectStoreSuccessState) {
      return;
    }

    final total = state.project.duration;
    var start = _longerOf(Duration.zero, _shorterOf(dragStart, dragEnd));
    var end = _shorterOf(total, _longerOf(dragStart, dragEnd));

    if (end - start < _minClipLength) {
      end = _shorterOf(total, start + _minClipLength);
      start = _longerOf(Duration.zero, end - _minClipLength);
    }

    store.state = ProjectStoreState.success(
      state.project,
      ClipEntity(start: start, end: end),
    );
  }

  void pause() => playerController.pause();

  Future<void> rename(String title) async {
    if (title.trim().isNotEmpty) {
      await _changeProject((id) => repository.renameProject(id, title));
    }
  }

  Future<bool> delete() async {
    final id = projectId;

    if (id == null) {
      return false;
    }

    playerController.unload();
    final result = await repository.deleteProject(id);

    if (result.isFailure) {
      store.state = ProjectStoreState.failure(result.failure);
      result.failure.throwError();
    }

    return true;
  }

  Future<void> renameClip(String clipId, String name) =>
      _changeProject((id) => repository.renameClip(id, clipId, name));

  Future<void> deleteClip(String clipId) =>
      _changeProject((id) => repository.deleteClip(id, clipId));

  Future<void> renameAnalysis(String analysisId, String name) =>
      _changeProject((id) => repository.renameAnalysis(id, analysisId, name));

  Future<void> deleteAnalysis(String analysisId) =>
      _changeProject((id) => repository.deleteAnalysis(id, analysisId));

  Future<void> renameTranscription(String jobId, String name) =>
      _changeProject((_) => repository.renameJob(jobId, name));

  Future<void> deleteTranscription(String jobId) =>
      _changeProject((_) => repository.deleteJob(jobId));

  Future<void> _changeProject(
    Future<Result<Object?>> Function(String projectId) run,
  ) async {
    final id = projectId;

    if (id == null) {
      return;
    }

    final result = await run(id);

    if (result.isFailure) {
      store.state = ProjectStoreState.failure(result.failure);
      result.failure.throwError();
    }

    await load();
  }

  static ClipEntity? _clipWithin(ClipEntity? clip, ProjectEntity project) {
    if (clip == null || clip.start >= project.duration) {
      return null;
    }

    return ClipEntity(
      start: clip.start,
      end: _shorterOf(clip.end, project.duration),
    );
  }

  static Duration _shorterOf(Duration firstTime, Duration secondTime) =>
      Duration(
        microseconds: math.min(
          firstTime.inMicroseconds,
          secondTime.inMicroseconds,
        ),
      );

  static Duration _longerOf(Duration firstTime, Duration secondTime) =>
      Duration(
        microseconds: math.max(
          firstTime.inMicroseconds,
          secondTime.inMicroseconds,
        ),
      );
}

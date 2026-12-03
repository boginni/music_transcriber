import 'dart:math' as math;

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../player/controllers/player_controller.dart';
import '../../server_status/controllers/server_status_controller.dart';
import 'project_store.dart';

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

  // The server refuses shorter clips.
  static const minClipLength = Duration(seconds: 2);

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
      store.state = ProjectStoreState.invalidParams();
      return;
    }
    final previous = store.state;
    if (previous is! ProjectStoreSuccessState) {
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
      switch (previous) {
        ProjectStoreSuccessState(:final selection) => selection,
        _ => _within(initialSelection, project) ?? project.recording.whole,
      },
    );
    if (previous is! ProjectStoreSuccessState) {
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

  void selectBetween(Duration a, Duration b) {
    final state = store.state;
    if (state is! ProjectStoreSuccessState) {
      return;
    }
    final total = state.project.duration;
    var start = _max(Duration.zero, _min(a, b));
    var end = _min(total, _max(a, b));
    if (end - start < minClipLength) {
      end = _min(total, start + minClipLength);
      start = _max(Duration.zero, end - minClipLength);
    }
    store.state = ProjectStoreState.success(
      state.project,
      ClipEntity(start: start, end: end),
    );
  }

  void pause() => playerController.pause();

  Future<void> rename(String title) async {
    if (title.trim().isNotEmpty) {
      await _change((id) => repository.renameProject(id, title));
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
      _change((id) => repository.renameClip(id, clipId, name));

  Future<void> deleteClip(String clipId) =>
      _change((id) => repository.deleteClip(id, clipId));

  Future<void> renameAnalysis(String analysisId, String name) =>
      _change((id) => repository.renameAnalysis(id, analysisId, name));

  Future<void> deleteAnalysis(String analysisId) =>
      _change((id) => repository.deleteAnalysis(id, analysisId));

  Future<void> renameTranscription(String jobId, String name) =>
      _change((_) => repository.renameJob(jobId, name));

  Future<void> deleteTranscription(String jobId) =>
      _change((_) => repository.deleteJob(jobId));

  Future<void> _change(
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

  static ClipEntity? _within(ClipEntity? clip, ProjectEntity project) {
    if (clip == null || clip.start >= project.duration) {
      return null;
    }
    return ClipEntity(
      start: clip.start,
      end: _min(clip.end, project.duration),
    );
  }

  static Duration _min(Duration a, Duration b) =>
      Duration(microseconds: math.min(a.inMicroseconds, b.inMicroseconds));

  static Duration _max(Duration a, Duration b) =>
      Duration(microseconds: math.max(a.inMicroseconds, b.inMicroseconds));
}

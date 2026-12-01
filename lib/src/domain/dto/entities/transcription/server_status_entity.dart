/// What the transcription server's GPU is doing, pushed live.
class ServerStatusEntity {
  /// null: no NVIDIA driver to ask.
  final GpuStatusEntity? gpu;

  /// null: idle.
  final TaskProgressEntity? task;

  const ServerStatusEntity({this.gpu, this.task});
}

class GpuStatusEntity {
  final String name;

  /// Whole card, every app (the desktop, games...).
  final int usedMb;
  final int totalMb;

  /// Held by the transcription server.
  final int serverMb;

  /// Compute load, 0..100.
  final int utilization;

  /// AI models loaded on it.
  final List<String> models;

  const GpuStatusEntity({
    required this.name,
    required this.usedMb,
    required this.totalMb,
    required this.serverMb,
    required this.utilization,
    required this.models,
  });

  double get memoryFraction => totalMb == 0 ? 0 : usedMb / totalMb;
}

/// A step of the work the server is doing.
enum TaskStage {
  decode,
  beats,
  detect,
  isolate,
  verify,
  separate,
  transcribe,
  sheet,
  unknown;

  static TaskStage fromJson(Object? value) => TaskStage.values.firstWhere(
    (s) => s.name == value,
    orElse: () => TaskStage.unknown,
  );
}

/// The two kinds of work the app shows a bar for.
enum TaskPhase {
  /// Finding and cutting out the instruments (or stems).
  isolate,
  transcribe,
}

class TaskPhaseEntity {
  final TaskPhase phase;

  /// Steps of this phase finished, of [total] (e.g. instruments isolated).
  final int done;
  final int total;

  /// 0..1, including the step in progress.
  final double fraction;

  const TaskPhaseEntity({
    required this.phase,
    required this.done,
    required this.total,
    required this.fraction,
  });
}

class TaskProgressEntity {
  /// The recording's title.
  final String title;
  final TaskStage stage;

  /// A model being loaded before the step can run (seconds), if any.
  final String? loadingModel;

  /// Progress per phase, in order (only those this task has).
  final List<TaskPhaseEntity> phases;

  /// The instrument the step works on, if any.
  final String? partName;

  /// 1-based.
  final int step;
  final int steps;

  /// Of the whole task, 0..1 (steps weighted by how long they take).
  final double fraction;
  final Duration elapsed;

  const TaskProgressEntity({
    required this.title,
    required this.stage,
    required this.step,
    required this.steps,
    required this.fraction,
    required this.elapsed,
    this.partName,
    this.loadingModel,
    this.phases = const [],
  });

  /// Extrapolated from the pace so far; null until there's enough of it.
  Duration? get remaining {
    if (fraction < 0.03 || elapsed.inSeconds < 5) {
      return null;
    }
    return elapsed * ((1 - fraction) / fraction);
  }
}

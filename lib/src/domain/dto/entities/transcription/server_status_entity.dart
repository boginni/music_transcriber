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

class TaskProgressEntity {
  /// The recording's title.
  final String title;
  final TaskStage stage;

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
  });

  /// Extrapolated from the pace so far; null until there's enough of it.
  Duration? get remaining {
    if (fraction < 0.03 || elapsed.inSeconds < 5) {
      return null;
    }
    return elapsed * ((1 - fraction) / fraction);
  }
}

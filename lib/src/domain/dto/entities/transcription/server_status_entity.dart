class ServerStatusEntity {
  // null: no NVIDIA driver to ask.
  final GpuStatusEntity? gpu;

  final TaskProgressEntity? task;

  const ServerStatusEntity({this.gpu, this.task});
}

class GpuStatusEntity {
  final String name;

  final int usedMb;
  final int totalMb;

  final int serverMb;

  final int utilization;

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

enum TaskPhase {
  isolate,
  transcribe,
}

class TaskPhaseEntity {
  final TaskPhase phase;

  final int done;
  final int total;

  final double fraction;

  const TaskPhaseEntity({
    required this.phase,
    required this.done,
    required this.total,
    required this.fraction,
  });
}

class TaskProgressEntity {
  final String title;
  final TaskStage stage;

  final String? loadingModel;

  final ModelActivityEntity? model;

  final List<TaskPhaseEntity> phases;

  final String? partName;

  // 1-based.
  final int step;
  final int steps;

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
    this.model,
    this.phases = const [],
  });

  // Extrapolated from the pace so far; null until there's enough of it.
  Duration? get remaining {
    if (fraction < 0.03 || elapsed.inSeconds < 5) {
      return null;
    }
    return elapsed * ((1 - fraction) / fraction);
  }
}

class ModelActivityEntity {
  final String name;
  final bool loading;

  // Loading: its weights in VRAM so far. Working: the server's VRAM.
  final double gb;

  // What that came to last time (weights; the peak while working); null
  // before it was ever measured.
  final double? expectedGb;

  const ModelActivityEntity({
    required this.name,
    required this.loading,
    required this.gb,
    this.expectedGb,
  });

  String get memory {
    String g(double v) => '${v.toStringAsFixed(1)}G';
    return expectedGb == null ? g(gb) : '${g(gb)}/${g(expectedGb!)}';
  }
}

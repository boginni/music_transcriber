import 'task_phase_enum.dart';
import 'task_stage_enum.dart';

class ServerStatusEntity {
  /// The [GpuStatusEntity], or null with no NVIDIA driver to ask.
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

class TaskPhaseEntity {
  final TaskPhaseEnum phase;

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
  final TaskStageEnum stage;

  final String? loadingModel;

  final ModelActivityEntity? model;

  final List<TaskPhaseEntity> phases;

  final String? partName;

  /// The [TaskProgressEntity]'s step, counted from 1.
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

  /// The time left at the pace of [elapsed], null until it's known.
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

  /// The VRAM in GB, the weights' while [loading], else the server's.
  final double gb;

  /// The [gb] it came to last time, null before it was measured.
  ///
  /// It is the weights' size while [loading], and the peak while working.
  final double? expectedGb;

  const ModelActivityEntity({
    required this.name,
    required this.loading,
    required this.gb,
    this.expectedGb,
  });

  String get memory {
    String g(double gigabytes) => '${gigabytes.toStringAsFixed(1)}G';

    return expectedGb == null ? g(gb) : '${g(gb)}/${g(expectedGb!)}';
  }
}

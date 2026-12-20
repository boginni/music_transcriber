import '../../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../../../domain/dto/entities/transcription/task_phase_enum.dart';
import '../../../../domain/dto/entities/transcription/task_stage_enum.dart';

class ServerStatusModel extends ServerStatusEntity {
  const ServerStatusModel({super.gpu, super.task});

  factory ServerStatusModel.fromJson(Map<String, dynamic> json) {
    final gpu = json['gpu'] as Map<String, dynamic>?;
    final task = json['task'] as Map<String, dynamic>?;

    TaskPhaseEntity? phaseFrom(Map<String, dynamic> phaseJson) {
      final phase = TaskPhaseEnum.values.asNameMap()[phaseJson['phase']];

      if (phase == null) {
        return null;
      }

      return TaskPhaseEntity(
        phase: phase,
        done: phaseJson['done'] as int,
        total: phaseJson['total'] as int,
        fraction: (phaseJson['fraction'] as num).toDouble(),
      );
    }

    return ServerStatusModel(
      gpu: gpu == null
          ? null
          : GpuStatusEntity(
              name: gpu['name'] as String? ?? 'GPU',
              usedMb: gpu['used_mb'] as int,
              totalMb: gpu['total_mb'] as int,
              serverMb: gpu['server_mb'] as int? ?? 0,
              utilization: gpu['util'] as int? ?? 0,
              models: (gpu['models'] as List? ?? const []).cast<String>(),
            ),
      task: task == null
          ? null
          : TaskProgressEntity(
              title: task['title'] as String,
              stage: TaskStageEnum.fromJson(task['stage']),
              partName: task['part_name'] as String?,
              loadingModel: task['loading'] as String?,
              model: switch (task['model']) {
                final Map<String, dynamic> model => ModelActivityEntity(
                  name: model['name'] as String,
                  loading: model['loading'] as bool? ?? false,
                  gb: (model['gb'] as num? ?? 0).toDouble(),
                  expectedGb: (model['expected_gb'] as num?)?.toDouble(),
                ),
                _ => null,
              },
              phases: (task['phases'] as List? ?? const [])
                  .cast<Map<String, dynamic>>()
                  .map(phaseFrom)
                  .nonNulls
                  .toList(),
              step: task['step'] as int,
              steps: task['steps'] as int,
              fraction: (task['fraction'] as num).toDouble(),
              elapsed: Duration(
                milliseconds: ((task['elapsed'] as num) * 1000).round(),
              ),
            ),
    );
  }
}

import '../../entities/transcription/model_size_enum.dart';

class CreateLabExperimentParamsEntity {
  final String projectId;
  final Duration start;
  final Duration end;
  final String name;
  final ModelSizeEnum isolator;
  final List<String> descriptions;

  const CreateLabExperimentParamsEntity({
    required this.projectId,
    required this.start,
    required this.end,
    required this.isolator,
    required this.descriptions,
    this.name = '',
  });
}

import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import 'lab_lines.dart';

class NewExperimentStore extends ChangeNotifier {
  final start = TextEditingController();
  final length = TextEditingController();
  final name = TextEditingController();
  final descriptions = TextEditingController();

  List<ProjectSummaryEntity> _projects = const [];
  ProjectSummaryEntity? _project;
  ModelSizeEnum _isolator = ModelSizeEnum.large;

  List<ProjectSummaryEntity> get projects => _projects;

  ProjectSummaryEntity? get project => _project;

  set project(ProjectSummaryEntity? value) {
    _project = value;
    notifyListeners();
  }

  ModelSizeEnum get isolator => _isolator;

  set isolator(ModelSizeEnum value) {
    _isolator = value;
    notifyListeners();
  }

  void reset(List<ProjectSummaryEntity> projects) {
    _projects = projects;
    _project = projects.firstOrNull;
    _isolator = ModelSizeEnum.large;
    start.text = '0';
    length.text = '60';
    name.clear();
    descriptions.clear();
    notifyListeners();
  }

  CreateLabExperimentParamsEntity? get params {
    final project = _project;
    final start = double.tryParse(this.start.text.replaceAll(',', '.'));
    final length = double.tryParse(this.length.text.replaceAll(',', '.'));
    final lines = labLines(descriptions.text);

    final isIncomplete = project == null || start == null || length == null;

    if (isIncomplete) {
      return null;
    }

    final isOutOfRange = start < 0 || length < 1 || lines.isEmpty;

    if (isOutOfRange) {
      return null;
    }

    Duration s(double seconds) =>
        Duration(microseconds: (seconds * 1e6).round());
    final end = s(start + length);

    return CreateLabExperimentParamsEntity(
      projectId: project.id,
      start: s(start),
      end: end > project.duration ? project.duration : end,
      name: name.text.trim(),
      isolator: _isolator,
      descriptions: lines,
    );
  }

  @override
  void dispose() {
    start.dispose();
    length.dispose();
    name.dispose();
    descriptions.dispose();
    super.dispose();
  }
}

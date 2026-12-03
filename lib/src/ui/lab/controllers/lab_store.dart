import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';

/// The lab page: the experiments, the open one, what is heard.
class LabStore extends ChangeNotifier {
  List<LabExperimentSummaryEntity>? _experiments;

  /// null: loading.
  List<LabExperimentSummaryEntity>? get experiments => _experiments;

  set experiments(List<LabExperimentSummaryEntity>? value) {
    _experiments = value;
    notifyListeners();
  }

  /// Projects whose recording a new experiment can clip.
  List<ProjectSummaryEntity> _projects = const [];

  List<ProjectSummaryEntity> get projects => _projects;

  set projects(List<ProjectSummaryEntity> value) {
    _projects = value;
    notifyListeners();
  }

  LabExperimentEntity? _open;

  LabExperimentEntity? get open => _open;

  set open(LabExperimentEntity? value) {
    _open = value;
    notifyListeners();
  }

  /// The id of the one heard: [clipId] or a cut's.
  String _heard = clipId;

  static const clipId = 'clip';

  String get heard => _heard;

  set heard(String value) {
    _heard = value;
    notifyListeners();
  }

  bool _running = false;

  /// Extracting (a GPU task: progress over the status socket).
  bool get running => _running;

  set running(bool value) {
    _running = value;
    notifyListeners();
  }

  bool _cancelling = false;

  bool get cancelling => _cancelling;

  set cancelling(bool value) {
    _cancelling = value;
    notifyListeners();
  }

  Failure? _failure;

  /// The last thing that went wrong (shown until the next action).
  Failure? get failure => _failure;

  set failure(Failure? value) {
    _failure = value;
    notifyListeners();
  }
}

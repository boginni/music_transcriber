import '../../../../domain/dto/entities/transcription/model_size.dart';
import '../../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../../domain/dto/entities/transcription/separation_mode.dart';
import 'instrument_detection_model.dart';
import 'transcription_job_model.dart';

Duration _seconds(Object? value) =>
    Duration(microseconds: ((value! as num) * 1000000).round());

DateTime _time(Object? value) =>
    DateTime.fromMillisecondsSinceEpoch(((value! as num) * 1000).round());

/// `GET /projects`.
class ProjectSummaryModel extends ProjectSummaryEntity {
  const ProjectSummaryModel({
    required super.id,
    required super.title,
    required super.created,
    required super.duration,
    required super.clips,
    required super.analyses,
    required super.transcriptions,
  });

  factory ProjectSummaryModel.fromJson(Map<String, dynamic> json) {
    return ProjectSummaryModel(
      id: json['id'] as String,
      title: json['title'] as String,
      created: _time(json['created']),
      duration: _seconds(json['duration']),
      clips: json['clips'] as int,
      analyses: json['analyses'] as int,
      transcriptions: json['transcriptions'] as int,
    );
  }
}

/// `GET /projects/{id}` (and `POST /projects`).
class ProjectModel extends ProjectEntity {
  const ProjectModel({
    required super.id,
    required super.title,
    required super.created,
    required super.duration,
    required super.peaks,
    required super.url,
    super.clips,
    super.analyses,
    super.transcriptions,
  });

  /// [baseUrl] prefixes the server's path to the recording.
  factory ProjectModel.fromJson(
    Map<String, dynamic> json, {
    required String baseUrl,
  }) {
    List<Map<String, dynamic>> list(String key) =>
        (json[key] as List? ?? const []).cast<Map<String, dynamic>>();
    return ProjectModel(
      id: json['id'] as String,
      title: json['title'] as String,
      created: _time(json['created']),
      duration: _seconds(json['duration']),
      peaks: [for (final p in json['peaks'] as List) (p as num).toDouble()],
      url: '$baseUrl${json['url']}',
      clips: [for (final c in list('clips')) ProjectClipModel.fromJson(c)],
      analyses: [
        for (final a in list('analyses')) AnalysisSummaryModel.fromJson(a),
      ],
      transcriptions: [
        for (final t in list('transcriptions'))
          TranscriptionJobModel.fromJson(t),
      ],
    );
  }
}

/// A clip, as `POST /projects/{id}/clips` and the project return it.
class ProjectClipModel extends ProjectClipEntity {
  const ProjectClipModel({
    required super.id,
    required super.start,
    required super.end,
    super.name,
  });

  factory ProjectClipModel.fromJson(Map<String, dynamic> json) {
    return ProjectClipModel(
      id: json['id'] as String,
      start: _seconds(json['start']),
      end: _seconds(json['end']),
      name: json['name'] as String? ?? '',
    );
  }
}

class AnalysisSummaryModel extends AnalysisSummaryEntity {
  const AnalysisSummaryModel({
    required super.id,
    required super.name,
    required super.clipId,
    required super.created,
    super.style,
    super.recommended,
    super.suggested,
    super.detector,
  });

  factory AnalysisSummaryModel.fromJson(Map<String, dynamic> json) {
    final recommended = json['recommended'];
    return AnalysisSummaryModel(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      clipId: json['clip'] as String,
      created: _time(json['created']),
      style: musicStyles[json['style']],
      recommended: recommended == null
          ? null
          : SeparationMode.fromJson(recommended, separated: false),
      suggested: (json['suggested'] as List? ?? const []).cast<String>(),
      detector: ModelSize.fromJson(json['detector']) ?? ModelSize.large,
    );
  }
}

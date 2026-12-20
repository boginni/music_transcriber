import '../../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import 'instrument_detection_model.dart';
import 'transcription_job_model.dart';

Duration _seconds(Object? seconds) =>
    Duration(microseconds: ((seconds! as num) * 1000000).round());

DateTime _time(Object? seconds) =>
    DateTime.fromMillisecondsSinceEpoch(((seconds! as num) * 1000).round());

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

  factory ProjectModel.fromJson(
    Map<String, dynamic> json, {
    required String baseUrl,
  }) {
    List<Map<String, dynamic>> list(String field) =>
        (json[field] as List? ?? const []).cast<Map<String, dynamic>>();

    return ProjectModel(
      id: json['id'] as String,
      title: json['title'] as String,
      created: _time(json['created']),
      duration: _seconds(json['duration']),
      peaks: [
        for (final peak in json['peaks'] as List) (peak as num).toDouble(),
      ],
      url: '$baseUrl${json['url']}',
      clips: [
        for (final clip in list('clips')) ProjectClipModel.fromJson(clip),
      ],
      analyses: [
        for (final analysis in list('analyses'))
          AnalysisSummaryModel.fromJson(analysis),
      ],
      transcriptions: [
        for (final transcription in list('transcriptions'))
          TranscriptionJobModel.fromJson(transcription),
      ],
    );
  }
}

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
          : SeparationModeEnum.fromJson(recommended, wasSeparated: false),
      suggested: (json['suggested'] as List? ?? const []).cast<String>(),
      detector: ModelSizeEnum.fromJson(json['detector']) ?? ModelSizeEnum.large,
    );
  }
}

import '../../../../domain/dto/entities/lab/lab_cut_op_enum.dart';
import '../../../../domain/dto/entities/lab/lab_cut_status_enum.dart';
import '../../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../../domain/dto/entities/transcription/model_size_enum.dart';

Duration _seconds(Object? seconds) =>
    Duration(microseconds: ((seconds! as num) * 1e6).round());

class LabExperimentSummaryModel extends LabExperimentSummaryEntity {
  const LabExperimentSummaryModel({
    required super.id,
    required super.name,
    required super.projectTitle,
    required super.start,
    required super.end,
    required super.isolator,
    required super.created,
    required super.cuts,
    required super.done,
    required super.rated,
  });

  factory LabExperimentSummaryModel.fromJson(Map<String, dynamic> json) =>
      LabExperimentSummaryModel(
        id: json['id'] as String,
        name: json['name'] as String,
        projectTitle: json['project_title'] as String,
        start: _seconds(json['start']),
        end: _seconds(json['end']),
        isolator:
            ModelSizeEnum.fromJson(json['isolator']) ?? ModelSizeEnum.large,
        created: DateTime.fromMillisecondsSinceEpoch(
          ((json['created'] as num) * 1000).round(),
        ),
        cuts: json['cuts'] as int,
        done: json['done'] as int,
        rated: json['rated'] as int,
      );
}

class LabExperimentModel extends LabExperimentEntity {
  const LabExperimentModel({
    required super.id,
    required super.name,
    required super.projectId,
    required super.projectTitle,
    required super.start,
    required super.end,
    required super.isolator,
    required super.clipUrl,
    required super.cuts,
  });

  factory LabExperimentModel.fromJson(
    Map<String, dynamic> json, {
    required String baseUrl,
  }) => LabExperimentModel(
    id: json['id'] as String,
    name: json['name'] as String,
    projectId: json['project_id'] as String,
    projectTitle: json['project_title'] as String,
    start: _seconds(json['start']),
    end: _seconds(json['end']),
    isolator: ModelSizeEnum.fromJson(json['isolator']) ?? ModelSizeEnum.large,
    clipUrl: '$baseUrl${json['clip_url']}',
    cuts: [
      for (final cut in (json['cuts'] as List).cast<Map<String, dynamic>>())
        _cutFromJson(cut, baseUrl),
    ],
  );

  static LabCutEntity _cutFromJson(Map<String, dynamic> cut, String baseUrl) {
    final metrics = cut['metrics'] as Map<String, dynamic>?;
    final closest = metrics?['closest'] as Map<String, dynamic>?;

    return LabCutEntity(
      id: cut['id'] as String,
      description: cut['description'] as String,
      status: LabCutStatusEnum.fromJson(cut['status']),
      parent: cut['parent'] as String?,
      op: LabCutOpEnum.fromJson(cut['op']),
      error: cut['error'] as String? ?? '',
      rating: cut['rating'] as int? ?? 0,
      notes: cut['notes'] as String? ?? '',
      took: _seconds(cut['seconds'] ?? 0),
      url: switch (cut['url']) {
        final String url => '$baseUrl$url',
        _ => null,
      },
      metrics: metrics == null
          ? null
          : LabCutMetricsEntity(
              levelDb: (metrics['level_db'] as num).toDouble(),
              bands: [
                for (final band in metrics['bands'] as List)
                  (band as num).toDouble(),
              ],
              closestId: closest?['id'] as String?,
              closestDescription: closest?['description'] as String?,
              closestCorrelation: (closest?['correlation'] as num?)?.toDouble(),
            ),
    );
  }
}

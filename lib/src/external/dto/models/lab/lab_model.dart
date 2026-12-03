import '../../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../../domain/dto/entities/transcription/model_size.dart';

Duration _seconds(Object? v) =>
    Duration(microseconds: ((v! as num) * 1e6).round());

/// `GET /lab` items.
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
        isolator: ModelSize.fromJson(json['isolator']) ?? ModelSize.large,
        created: DateTime.fromMillisecondsSinceEpoch(
          ((json['created'] as num) * 1000).round(),
        ),
        cuts: json['cuts'] as int,
        done: json['done'] as int,
        rated: json['rated'] as int,
      );
}

/// `GET /lab/{id}`; file paths made absolute with the server's URL.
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
    isolator: ModelSize.fromJson(json['isolator']) ?? ModelSize.large,
    clipUrl: '$baseUrl${json['clip_url']}',
    cuts: [
      for (final c in (json['cuts'] as List).cast<Map<String, dynamic>>())
        _cut(c, baseUrl),
    ],
  );

  static LabCutEntity _cut(Map<String, dynamic> c, String baseUrl) {
    final m = c['metrics'] as Map<String, dynamic>?;
    final closest = m?['closest'] as Map<String, dynamic>?;
    return LabCutEntity(
      id: c['id'] as String,
      description: c['description'] as String,
      status: LabCutStatus.fromJson(c['status']),
      parent: c['parent'] as String?,
      op: LabCutOp.fromJson(c['op']),
      error: c['error'] as String? ?? '',
      rating: c['rating'] as int? ?? 0,
      notes: c['notes'] as String? ?? '',
      took: _seconds(c['seconds'] ?? 0),
      url: switch (c['url']) {
        final String url => '$baseUrl$url',
        _ => null,
      },
      metrics: m == null
          ? null
          : LabCutMetricsEntity(
              levelDb: (m['level_db'] as num).toDouble(),
              bands: [
                for (final b in m['bands'] as List) (b as num).toDouble(),
              ],
              closestId: closest?['id'] as String?,
              closestDescription: closest?['description'] as String?,
              closestCorrelation: (closest?['correlation'] as num?)?.toDouble(),
            ),
    );
  }
}

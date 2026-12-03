import '../../../../domain/dto/entities/transcription/history_entity.dart';

/// The sheet's `history`.
class HistoryModel extends HistoryEntity {
  const HistoryModel({required super.current, required super.versions});

  static HistoryEntity? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    Map<String, int> counts(Object? m) => {
      for (final e in (m as Map? ?? const {}).entries)
        e.key as String: e.value as int,
    };
    return HistoryModel(
      current: json['current'] as int,
      versions: [
        for (final v
            in (json['versions'] as List).cast<Map<dynamic, dynamic>>())
          VersionEntity(
            id: v['id'] as int,
            step: v['step'] as String,
            created: DateTime.fromMillisecondsSinceEpoch(
              ((v['created'] as num) * 1000).round(),
            ),
            parent: v['parent'] as int?,
            notes: counts(v['notes']),
            changed: counts(v['changed']),
          ),
      ],
    );
  }
}

/// `GET /steps`.
class StepModel extends StepEntity {
  const StepModel({
    required super.id,
    required super.name,
    required super.description,
    super.setting,
  });

  factory StepModel.fromJson(Map<String, dynamic> json) => StepModel(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    setting: switch (json['setting']) {
      final Map<String, dynamic> s => StepSettingEntity(
        label: s['label'] as String,
        unit: s['unit'] as String,
        min: (s['min'] as num).toDouble(),
        max: (s['max'] as num).toDouble(),
        defaultValue: (s['default'] as num).toDouble(),
        step: (s['step'] as num).toDouble(),
      ),
      _ => null,
    },
  );
}

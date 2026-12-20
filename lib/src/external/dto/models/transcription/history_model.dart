import '../../../../domain/dto/entities/transcription/history_entity.dart';

class HistoryModel extends HistoryEntity {
  const HistoryModel({required super.current, required super.versions});

  static HistoryEntity? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }

    Map<String, int> counts(Object? json) => {
      for (final partCount in (json as Map? ?? const {}).entries)
        partCount.key as String: partCount.value as int,
    };

    return HistoryModel(
      current: json['current'] as int,
      versions: [
        for (final version
            in (json['versions'] as List).cast<Map<dynamic, dynamic>>())
          VersionEntity(
            id: version['id'] as int,
            step: version['step'] as String,
            created: DateTime.fromMillisecondsSinceEpoch(
              ((version['created'] as num) * 1000).round(),
            ),
            parent: version['parent'] as int?,
            notes: counts(version['notes']),
            changed: counts(version['changed']),
          ),
      ],
    );
  }
}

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
      final Map<String, dynamic> setting => StepSettingEntity(
        label: setting['label'] as String,
        unit: setting['unit'] as String,
        min: (setting['min'] as num).toDouble(),
        max: (setting['max'] as num).toDouble(),
        defaultValue: (setting['default'] as num).toDouble(),
        step: (setting['step'] as num).toDouble(),
      ),
      _ => null,
    },
  );
}

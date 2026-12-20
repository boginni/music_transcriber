class HistoryEntity {
  final int current;

  final List<VersionEntity> versions;

  const HistoryEntity({required this.current, required this.versions});

  VersionEntity? get currentVersion =>
      versions.where((v) => v.id == current).firstOrNull;

  int? get parentOfCurrent => currentVersion?.parent;
}

class VersionEntity {
  final int id;

  final String step;
  final DateTime created;

  final int? parent;

  final Map<String, int> notes;

  /// The notes each part gained over its parent [VersionEntity], negative when removed.
  final Map<String, int> changed;

  const VersionEntity({
    required this.id,
    required this.step,
    required this.created,
    required this.parent,
    required this.notes,
    required this.changed,
  });

  static const transcription = 'transcription';

  int get totalChange => changed.values.fold(0, (a, b) => a + b);
}

class StepEntity {
  final String id;
  final String name;
  final String description;

  final StepSettingEntity? setting;

  const StepEntity({
    required this.id,
    required this.name,
    required this.description,
    this.setting,
  });
}

class StepSettingEntity {
  final String label;
  final String unit;
  final double min;
  final double max;
  final double defaultValue;

  final double step;

  const StepSettingEntity({
    required this.label,
    required this.unit,
    required this.min,
    required this.max,
    required this.defaultValue,
    required this.step,
  });

  int get divisions => ((max - min) / step).round();
}

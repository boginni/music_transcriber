/// Every version of a transcription's notes: the AI's output, then each
/// post-processing step run on it. Restoring an older version and running a
/// step from it starts a branch ([VersionEntity.parent]).
class HistoryEntity {
  /// The version on the sheet.
  final int current;

  /// Oldest first.
  final List<VersionEntity> versions;

  const HistoryEntity({required this.current, required this.versions});

  VersionEntity? get currentVersion =>
      versions.where((v) => v.id == current).firstOrNull;

  /// What undo goes back to.
  int? get parentOfCurrent => currentVersion?.parent;
}

class VersionEntity {
  final int id;

  /// A post-processing step's id ([StepEntity.id]), or [transcription].
  final String step;
  final DateTime created;

  /// The version it was made from; null for the transcription.
  final int? parent;

  /// Notes per part.
  final Map<String, int> notes;

  /// Notes per part vs [parent] (negative: removed).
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

/// A post-processing step the server can run on a transcription's notes.
class StepEntity {
  final String id;
  final String name;
  final String description;

  /// The number it is run with, chosen first (null: none).
  final StepSettingEntity? setting;

  const StepEntity({
    required this.id,
    required this.name,
    required this.description,
    this.setting,
  });
}

/// A step's one setting: e.g. how many dB quieter, how many octaves away.
class StepSettingEntity {
  final String label;
  final String unit;
  final double min;
  final double max;
  final double defaultValue;

  /// Slider increment.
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

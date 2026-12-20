enum LabCutStatusEnum {
  pending,
  done,
  failed;

  static LabCutStatusEnum fromJson(Object? json) => switch (json) {
    'done' => done,
    'failed' => failed,
    _ => pending,
  };
}

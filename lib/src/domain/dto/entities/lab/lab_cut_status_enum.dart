enum LabCutStatusEnum {
  pending,
  done,
  failed;

  static LabCutStatusEnum fromJson(Object? value) => switch (value) {
    'done' => done,
    'failed' => failed,
    _ => pending,
  };
}

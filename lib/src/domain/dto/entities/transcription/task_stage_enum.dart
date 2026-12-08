enum TaskStageEnum {
  decode,
  beats,
  detect,
  isolate,
  verify,
  separate,
  transcribe,
  sheet,
  unknown;

  static TaskStageEnum fromJson(Object? value) =>
      TaskStageEnum.values.firstWhere(
        (s) => s.name == value,
        orElse: () => TaskStageEnum.unknown,
      );
}

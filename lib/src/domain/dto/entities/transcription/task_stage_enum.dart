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

  static TaskStageEnum fromJson(Object? json) =>
      TaskStageEnum.values.firstWhere(
        (s) => s.name == json,
        orElse: () => TaskStageEnum.unknown,
      );
}

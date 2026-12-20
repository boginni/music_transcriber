/// QUIRK: MuScriptor comes in these sizes, and has no "base".
enum MuscriptorSizeEnum {
  large,
  medium,
  small;

  static MuscriptorSizeEnum? fromJson(Object? json) =>
      MuscriptorSizeEnum.values.asNameMap()[json];
}

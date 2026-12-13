/// MuScriptor's sizes (it has no "base").
enum MuscriptorSizeEnum {
  large,
  medium,
  small;

  static MuscriptorSizeEnum? fromJson(Object? value) =>
      MuscriptorSizeEnum.values.asNameMap()[value];
}

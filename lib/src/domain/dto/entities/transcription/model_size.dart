enum ModelSize {
  large,
  base,
  small;

  static ModelSize? fromJson(Object? value) => switch (value) {
    'large' => large,
    'base' => base,
    'small' => small,
    _ => null,
  };
}

// MuScriptor's sizes (it has no "base").
enum MuscriptorSize {
  large,
  medium,
  small;

  static MuscriptorSize? fromJson(Object? value) =>
      MuscriptorSize.values.asNameMap()[value];
}

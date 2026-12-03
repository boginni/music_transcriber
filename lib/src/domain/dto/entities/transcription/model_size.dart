/// Sizes of the AI models that can be chosen: PE-A-Frame (which instruments
/// play) and SAM Audio (cutting each one out). Large is the most accurate;
/// smaller ones load faster and need less VRAM.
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

/// MuScriptor's sizes (it has no "base").
enum MuscriptorSize {
  large,
  medium,
  small;

  static MuscriptorSize? fromJson(Object? value) =>
      MuscriptorSize.values.asNameMap()[value];
}

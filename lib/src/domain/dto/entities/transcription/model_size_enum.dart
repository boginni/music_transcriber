enum ModelSizeEnum {
  large,
  base,
  small;

  static ModelSizeEnum? fromJson(Object? json) => switch (json) {
    'large' => large,
    'base' => base,
    'small' => small,
    _ => null,
  };
}

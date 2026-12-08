enum ModelSizeEnum {
  large,
  base,
  small;

  static ModelSizeEnum? fromJson(Object? value) => switch (value) {
    'large' => large,
    'base' => base,
    'small' => small,
    _ => null,
  };
}

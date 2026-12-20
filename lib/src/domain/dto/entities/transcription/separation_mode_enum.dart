enum SeparationModeEnum {
  none,

  stems,

  instruments;

  /// Parses the server's [json], or [wasSeparated] for jobs saved before it existed.
  static SeparationModeEnum fromJson(
    Object? json, {
    required bool wasSeparated,
  }) {
    final named = SeparationModeEnum.values.asNameMap()[json];

    return named ?? (wasSeparated ? stems : none);
  }
}

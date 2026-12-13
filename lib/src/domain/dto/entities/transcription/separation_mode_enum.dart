enum SeparationModeEnum {
  none,

  stems,

  instruments;

  /// Parses the server's value; jobs saved before it existed only say whether
  /// they were separated.
  static SeparationModeEnum fromJson(Object? value, {required bool separated}) {
    final named = SeparationModeEnum.values.asNameMap()[value];

    return named ?? (separated ? stems : none);
  }
}

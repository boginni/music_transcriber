enum SeparationMode {
  none,

  stems,

  instruments;

  // Parses the server's value; jobs saved before it existed only say whether
  // they were separated.
  static SeparationMode fromJson(Object? value, {required bool separated}) {
    final named = SeparationMode.values.asNameMap()[value];
    return named ?? (separated ? stems : none);
  }
}

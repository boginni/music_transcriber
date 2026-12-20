enum LabelModeEnum {
  /// The cut is labelled with every chosen instrument, unlike [own].
  ///
  /// QUIRK: notes that leaked in from another instrument get its label and are
  /// dropped, unless this cut is the louder one at that pitch.
  all,

  own,

  none;

  static LabelModeEnum fromJson(Object? json) =>
      LabelModeEnum.values.asNameMap()[json] ?? all;
}

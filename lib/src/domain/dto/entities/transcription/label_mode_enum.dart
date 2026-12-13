enum LabelModeEnum {
  /// Every chosen instrument: notes that leaked in from another one get its
  /// label and are dropped (unless this cut is the louder one at the pitch).
  all,

  own,

  none;

  static LabelModeEnum fromJson(Object? value) =>
      LabelModeEnum.values.asNameMap()[value] ?? all;
}

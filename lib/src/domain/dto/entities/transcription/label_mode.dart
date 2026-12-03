enum LabelMode {
  // Every chosen instrument: notes that leaked in from another one get its
  // label and are dropped (unless this cut is the louder one at the pitch).
  all,

  own,

  none;

  static LabelMode fromJson(Object? value) =>
      LabelMode.values.asNameMap()[value] ?? all;
}

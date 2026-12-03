/// What MuScriptor is told when transcribing an instrument's isolated cut.
enum LabelMode {
  /// Every chosen instrument: notes that leaked in from another one get its
  /// label and are dropped (unless this cut is the louder one at the pitch).
  all,

  /// Only this instrument: every note is written as it.
  own,

  /// Nothing: it labels freely, and every note it writes is this one's.
  none;

  static LabelMode fromJson(Object? value) =>
      LabelMode.values.asNameMap()[value] ?? all;
}

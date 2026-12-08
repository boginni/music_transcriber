enum LabCutOpEnum {
  sam,

  removeDrums;

  static LabCutOpEnum fromJson(Object? value) =>
      value == 'remove_drums' ? removeDrums : sam;

  String toJson() => this == removeDrums ? 'remove_drums' : 'sam';
}

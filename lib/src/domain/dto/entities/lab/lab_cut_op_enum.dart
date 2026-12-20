enum LabCutOpEnum {
  sam,

  removeDrums;

  static LabCutOpEnum fromJson(Object? json) =>
      json == 'remove_drums' ? removeDrums : sam;

  String toJson() => this == removeDrums ? 'remove_drums' : 'sam';
}

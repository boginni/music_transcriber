enum LabPresetEnum {
  guitar([
    'distorted electric guitar',
    'heavy metal rhythm guitar',
    'palm-muted distorted guitar riff',
    'distorted guitar power chords',
    'electric guitar through a high-gain amplifier',
    'metal guitar',
  ]),
  roles([
    'the lead melody',
    'the main melody instrument',
    'the rhythm accompaniment',
    'the rhythm section',
    'the background chords',
  ]),
  violin(['violin', 'solo violin melody', 'bowed string instrument']),
  bass(['electric bass']);

  const LabPresetEnum(this.descriptions);

  final List<String> descriptions;
}

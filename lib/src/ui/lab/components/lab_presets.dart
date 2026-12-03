/// Descriptions to try, by what they're after (docs/sam-description-lab.md).
enum LabPreset {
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

  const LabPreset(this.descriptions);

  final List<String> descriptions;
}

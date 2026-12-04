import 'package:flutter_test/flutter_test.dart';
import 'package:sheet_music/sheet_music.dart';

void main() {
  // 2 s bars; bar 1 starts at -0.5 s, bar 2 at 1.5, bar 3 at 3.5, bar 4 at 5.5.
  const timing = TimingEntity(
    bpm: 120,
    beatsPerBar: 4,
    lead: 0.5,
    steady: true,
  );

  test(
    'given a time inside a bar '
    'when jumping a bar back or forward '
    'then it lands on the previous or next bar line',
    () {
      expect(timing.barStartFrom(4.2, -1), 1.5);
      expect(timing.barStartFrom(4.2, 1), 5.5);
    },
  );

  test(
    'given a time on a bar line, or just before it '
    'when jumping back '
    'then it goes one bar, not two',
    () {
      expect(timing.barStartFrom(3.5, -1), 1.5);
      expect(timing.barStartFrom(3.48, -1), 1.5);
      expect(timing.barStartFrom(3.52, -1), 1.5);
    },
  );

  test(
    'given a detected tempo with a fraction '
    'when playing at its rounded BPM '
    'then the speed is exactly 1, and other BPMs scale from the real tempo',
    () {
      const detected = TimingEntity(
        bpm: 119.6,
        beatsPerBar: 4,
        lead: 0,
        steady: true,
      );

      expect(detected.bpmAt(1), 120);
      expect(detected.speedFor(120), 1);
      expect(detected.speedFor(60), closeTo(60 / 119.6, 1e-9));
      expect(detected.bpmAt(detected.speedFor(90)), 90);
    },
  );
}

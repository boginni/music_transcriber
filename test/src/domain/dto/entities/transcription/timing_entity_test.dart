import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/timing_entity.dart';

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
}

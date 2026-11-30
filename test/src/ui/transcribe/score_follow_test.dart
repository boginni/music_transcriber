import 'package:app_template/src/ui/transcribe/score_follow.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final follow = FollowData.fromJson({
    'notes': [
      [0, 0.1, 0.2, 0.01, 0.01, 0.0, 1.0],
      [1, 0.5, 0.2, 0.01, 0.01, 2.0, 3.0],
    ],
    'cursor': [
      [0.0, 0, 0.10, 0.1, 0.3],
      [0.5, 0, 0.30, 0.1, 0.3],
      [1.0, 0, 0.20, 0.5, 0.7], // next system, same page
      [2.0, 1, 0.50, 0.1, 0.3],
    ],
  });

  test('groups notes by page', () {
    expect(follow.notesByPage[0], hasLength(1));
    expect(follow.notesByPage[1]!.single.start, 2.0);
  });

  test('cursorAt returns the last event at or before the time', () {
    expect(follow.cursorAt(-1), isNull);
    expect(follow.cursorAt(0.49)!.x, 0.10);
    expect(follow.cursorAt(0.5)!.x, 0.30);
    expect(follow.cursorAt(99)!.page, 1);
    expect(follow.cursorAt(1.2)!.system, (0, 0.5));
  });

  test('eventNear picks the closest beat in the clicked system', () {
    expect(follow.eventNear(0, const Offset(0.28, 0.2))!.time, 0.5);
    expect(follow.eventNear(0, const Offset(0.28, 0.6))!.time, 1.0);
    expect(follow.eventNear(0, const Offset(0.28, 0.95)), isNull);
  });
}

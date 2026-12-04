import 'package:flutter/foundation.dart';

class ScoreViewOptionsEntity {
  const ScoreViewOptionsEntity({
    this.hiddenParts = const {},
    this.noteNames,
    this.staffSpace = 8,
    this.horizontal = false,
    this.follow = true,
  });

  final Set<String> hiddenParts;

  // Seven names, C to B, written under the notes; null writes none.
  final List<String>? noteNames;

  // Pixels between two staff lines: the zoom.
  final double staffSpace;

  // One long line scrolled sideways, instead of lines down the page.
  final bool horizontal;

  // Scroll to keep the playhead in view while playing.
  final bool follow;

  // Whether going from this to other needs a new layout (anything but which
  // parts are hidden, or follow).
  bool engravesDifferently(ScoreViewOptionsEntity other) =>
      other.staffSpace != staffSpace ||
      other.horizontal != horizontal ||
      !listEquals(other.noteNames, noteNames);

  ScoreViewOptionsEntity copyWith({
    Set<String>? hiddenParts,
    List<String>? Function()? noteNames,
    double? staffSpace,
    bool? horizontal,
    bool? follow,
  }) {
    return ScoreViewOptionsEntity(
      hiddenParts: hiddenParts ?? this.hiddenParts,
      noteNames: noteNames == null ? this.noteNames : noteNames(),
      staffSpace: staffSpace ?? this.staffSpace,
      horizontal: horizontal ?? this.horizontal,
      follow: follow ?? this.follow,
    );
  }
}

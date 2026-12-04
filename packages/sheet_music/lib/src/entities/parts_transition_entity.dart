// Parts fading out of the sheet, or back in. Hiding fades the staves into
// the page, then closes the gap; showing opens the gap, then fades them in.
class PartsTransitionEntity {
  const PartsTransitionEntity({
    required this.parts,
    required this.hiding,
    this.time = 0,
    this.started = false,
  });

  final Set<String> parts;
  final bool hiding;

  // 0..1 of the animation's run.
  final double time;

  // Whether the animation running it has been started.
  final bool started;

  // 0 on the sheet, 1 gone.
  double get gone => hiding ? time : 1 - time;

  // The first part of `gone` fades, the rest closes up.
  static const fadeShare = 0.45;

  static const duration = Duration(milliseconds: 450);

  PartsTransitionEntity copyWith({double? time, bool? started}) {
    return PartsTransitionEntity(
      parts: parts,
      hiding: hiding,
      time: time ?? this.time,
      started: started ?? this.started,
    );
  }
}

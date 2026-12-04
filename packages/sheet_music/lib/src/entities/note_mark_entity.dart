// How one note on the sheet is lit: the element `element` of staff `staff`
// on the line being played.
class NoteMarkEntity {
  const NoteMarkEntity({
    required this.staff,
    required this.element,
    this.fade = 0,
    this.glow = 0,
    this.pop = 1,
  });

  final int staff;
  final int element;

  // 0 in the lit color, 1 back to ink.
  final double fade;

  // 0..1: a halo on freshly struck heads.
  final double glow;

  // How big its note names are drawn (1 = normal).
  final double pop;

  @override
  bool operator ==(Object other) =>
      other is NoteMarkEntity &&
      other.staff == staff &&
      other.element == element &&
      other.fade == fade &&
      other.glow == glow &&
      other.pop == pop;

  @override
  int get hashCode => Object.hash(staff, element, fade, glow, pop);
}

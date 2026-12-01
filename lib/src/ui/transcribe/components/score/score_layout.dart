import 'dart:math' as math;

import '../../../../domain/dto/entities/transcription/score_entity.dart';

/// Where everything of a [ScoreEntity] goes at a given width. All lengths are in
/// pixels; [sp] (one staff space, the gap between two staff lines) sets the
/// zoom. Pure geometry, so it is computed once per width and drawn many times.
class ScoreLayout {
  ScoreLayout._(this.score, this.sp, this.width, this.systems);

  /// Lays [score] out in lines ("systems") of whole bars that fill [width].
  /// With [noteNames], each staff gets room for the notes' names. With
  /// [singleLine], every bar goes on one line at its natural width (the
  /// horizontal view) and [width] is ignored.
  factory ScoreLayout.compute(
    ScoreEntity score,
    double width, {
    double sp = 8,
    bool noteNames = false,
    bool singleLine = false,
  }) {
    final m = _Metrics(score, sp, noteNames: noteNames);
    final bars = [for (var b = 0; b < score.bars; b++) m.bar(b)];
    final lineWidth = singleLine
        ? m.headerWidth(first: true) +
              bars.fold(0.0, (w, b) => w + b.naturalWidth) +
              sp
        : width;

    // Greedy line breaking on natural widths.
    final lines = <List<_Bar>>[];
    var line = <_Bar>[];
    var used = 0.0;
    for (final bar in bars) {
      final available =
          lineWidth - m.headerWidth(first: lines.isEmpty && line.isEmpty);
      if (line.isNotEmpty && used + bar.naturalWidth > available) {
        lines.add(line);
        line = [];
        used = 0;
      }
      line.add(bar);
      used += bar.naturalWidth;
    }
    if (line.isNotEmpty) lines.add(line);

    final systems = <SystemLayout>[];
    var top = 0.0;
    for (final (i, bars) in lines.indexed) {
      final system = m.system(
        bars,
        width: lineWidth,
        first: i == 0,
        last: i == lines.length - 1,
        top: top,
      );
      systems.add(system);
      top += system.height;
    }
    m.linkTies(systems);
    return ScoreLayout._(score, sp, lineWidth, systems);
  }

  final ScoreEntity score;
  final double sp;
  final double width;
  final List<SystemLayout> systems;

  double get height => systems.isEmpty ? 0 : systems.last.bottom;

  /// The system playing at [quarters], or -1 before the first.
  int systemAt(double quarters) {
    var lo = 0;
    var hi = systems.length - 1;
    var found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (systems[mid].startQ <= quarters) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return found;
  }
}

/// Where a staff's note names go: above it, or below the lower staff of a
/// grand staff (so its names don't sit under the upper staff's notes).
class NameBand {
  const NameBand({
    required this.top,
    required this.bottom,
    required this.below,
  });

  final double top;
  final double bottom;
  final bool below;
}

/// One line of music: every staff, for bars [firstBar, endBar).
class SystemLayout {
  SystemLayout({
    required this.firstBar,
    required this.endBar,
    required this.top,
    required this.height,
    required this.staffTops,
    required this.headerX,
    required this.musicX,
    required this.right,
    required this.barLines,
    required this.slots,
    required this.elements,
    required this.first,
    required this.startQ,
    required this.endQ,
    this.nameBands,
  });

  /// Per staff, the band its note names go in (null: no names on it);
  /// null without note names.
  final List<NameBand?>? nameBands;

  final int firstBar;
  final int endBar;

  /// Y of this system within the whole score, and its height.
  final double top;
  final double height;
  double get bottom => top + height;

  /// Y of each staff's top line, relative to [top].
  final List<double> staffTops;

  /// Where staff lines start (after the labels) and where the clef goes.
  final double headerX;

  /// Where the first bar starts (after clef, key and time signature).
  final double musicX;
  final double right;

  /// X of the bar line closing each bar.
  final List<double> barLines;

  /// Every onset on this line, in time order: (quarters, x of the noteheads).
  final List<(double, double)> slots;

  /// Per staff, its notes and rests in time order.
  final List<List<ElementLayout>> elements;

  /// Whether this is the first line (it shows the time signature).
  final bool first;

  /// Score positions (quarter notes) this line covers.
  final double startQ;
  final double endQ;

  /// X of the playback cursor at [quarters], gliding between onsets.
  double cursorX(double quarters) {
    if (slots.isEmpty) return musicX;
    var i = 0;
    while (i + 1 < slots.length && slots[i + 1].$1 <= quarters) {
      i++;
    }
    final (q0, x0) = slots[i];
    final (q1, x1) = i + 1 < slots.length ? slots[i + 1] : (endQ, right);
    if (quarters <= q0 || q1 <= q0) return x0;
    return x0 + (x1 - x0) * ((quarters - q0) / (q1 - q0)).clamp(0, 1);
  }

  /// The onset closest to [x] (for click-to-seek), in quarters.
  double? quartersNear(double x) {
    double? best;
    var bestDx = double.infinity;
    for (final (q, sx) in slots) {
      final dx = (sx - x).abs();
      if (dx < bestDx) {
        bestDx = dx;
        best = q;
      }
    }
    return best;
  }
}

class ElementLayout {
  ElementLayout({
    required this.element,
    required this.x,
    required this.heads,
    required this.stemUp,
  });

  final ScoreElementEntity element;

  /// Center of the (undisplaced) noteheads, or of the rest.
  final double x;
  final List<HeadLayout> heads;
  final bool stemUp;

  /// Where ties leaving this element end: the next element's x, or the end
  /// of the line when it is on the next one.
  double? tieToX;

  /// The tie arriving at this element starts on the previous line.
  bool tieFromPreviousLine = false;
}

class HeadLayout {
  const HeadLayout(this.note, this.position, this.dx, this.accidentalColumn);

  final ScoreNoteEntity note;

  /// Half-spaces above the staff's bottom line.
  final int position;

  /// Sideways shift (chords with seconds put one head on the other side).
  final double dx;

  /// 0 = right next to the notehead, 1 = one column further left, ...
  final int accidentalColumn;
}

// --------------------------------------------------------------- internals

/// Spacing rules, in staff spaces.
abstract final class Spacing {
  static const labelWidth = 6.0;
  static const clef = 3.6;
  static const keyAccidental = 1.0;
  static const timeSignature = 2.6;
  static const barPadStart = 1.4;
  static const barPadEnd = 0.8;
  static const accidental = 1.2;
  static const staffGap = 1.5;
  static const systemGap = 3.0;
  static const minAbove = 3.0;
  static const minBelow = 2.5;
  static const stem = 3.5;
  static const headWidth = 1.3;

  /// Room after an onset whose shortest note lasts [quarters].
  static double after(double quarters) => 1.5 + 2.2 * math.sqrt(quarters);
}

class _Bar {
  _Bar(this.index, this.onsets, this.naturalWidth);

  final int index;

  /// Offset in bar (quarters) -> natural room before (accidentals) and after.
  final Map<double, (double, double)> onsets;
  final double naturalWidth;
}

class _Metrics {
  _Metrics(this.score, this.sp, {this.noteNames = false});

  final ScoreEntity score;
  final double sp;
  final bool noteNames;

  /// One row of note names.
  static const nameRow = 1.25;

  double headerWidth({required bool first}) =>
      sp *
      (Spacing.labelWidth +
          Spacing.clef +
          score.sharps.abs() * Spacing.keyAccidental +
          (first ? Spacing.timeSignature : 0) +
          0.6);

  _Bar bar(int b) {
    final onsets = <double, (double, double)>{};
    for (final staff in score.staves) {
      if (b >= staff.measures.length) continue;
      for (final el in staff.measures[b]) {
        final before = el.notes.any((n) => n.accidental.isNotEmpty)
            ? Spacing.accidental * sp
            : 0.0;
        final after =
            Spacing.after(el.duration) * sp + (el.dots > 0 ? 0.6 * sp : 0);
        final (b0, a0) = onsets[el.offset] ?? (0.0, double.infinity);
        onsets[el.offset] = (math.max(b0, before), math.min(a0, after));
      }
    }
    if (onsets.isEmpty) onsets[0] = (0, Spacing.after(4) * sp);
    final natural =
        (Spacing.barPadStart + Spacing.barPadEnd) * sp +
        onsets.values.fold(0.0, (w, o) => w + o.$1 + o.$2);
    return _Bar(b, onsets, natural);
  }

  /// Vertical room a staff needs above its top line and below its bottom line
  /// for the notes in [bars].
  /// Room above and below a staff for its notes in [bars], plus the note
  /// names' height when they are on (0: none to write).
  (double, double, double) _extent(ScoreStaffEntity staff, List<_Bar> bars) {
    var hi = 8;
    var lo = 0;
    var rows = 0; // the most names stacked over one chord
    for (final bar in bars) {
      if (bar.index >= staff.measures.length) continue;
      for (final el in staff.measures[bar.index]) {
        rows = math.max(rows, el.notes.length);
        for (final n in el.notes) {
          final p = staff.position(n);
          hi = math.max(hi, p);
          lo = math.min(lo, p);
        }
      }
    }
    // Stems reach ~3.5 spaces past the heads: names clear them.
    final clear = noteNames && rows > 0 ? 3.6 : 1.5;
    return (
      sp * math.max(Spacing.minAbove, (hi - 8) / 2 + clear),
      sp * math.max(Spacing.minBelow, -lo / 2 + clear),
      noteNames ? sp * (rows * nameRow + 0.3) : 0.0,
    );
  }

  /// The lower staff of each grand staff: its names go below it.
  Set<int> get _namesBelow => {
    for (final g in score.groups)
      if (g.length > 1) g.last,
  };

  SystemLayout system(
    List<_Bar> bars, {
    required double width,
    required bool first,
    required bool last,
    required double top,
  }) {
    // Vertical: each staff gets the room its notes need.
    final staffTops = <double>[];
    final nameBands = <NameBand?>[];
    final namesBelow = _namesBelow;
    var y = 0.0;
    for (final (i, staff) in score.staves.indexed) {
      final (above, below, names) = _extent(staff, bars);
      final under = namesBelow.contains(i);
      final roomAbove = above + (under ? 0 : names);
      y += i == 0 ? roomAbove : roomAbove + Spacing.staffGap * sp;
      staffTops.add(y);
      final bottomLine = y + 4 * sp;
      nameBands.add(
        names == 0
            ? null
            : under
            ? NameBand(
                top: bottomLine + below,
                bottom: bottomLine + below + names,
                below: true,
              )
            : NameBand(top: y - above - names, bottom: y - above, below: false),
      );
      y = bottomLine + below + (under ? names : 0);
    }
    final height = y + Spacing.systemGap * sp;

    // Horizontal: stretch the room after each onset to fill the line (the
    // last line only if it is nearly full anyway).
    final headerX = Spacing.labelWidth * sp;
    final musicX = headerWidth(first: first);
    final natural = bars.fold(0.0, (w, b) => w + b.naturalWidth);
    final stretchable = bars.fold(
      0.0,
      (w, b) => w + b.onsets.values.fold(0.0, (s, o) => s + o.$2),
    );
    final spare = width - musicX - natural;
    final stretch = last && spare > 0.3 * (width - musicX)
        ? 1.0
        : math.max(0.5, 1 + spare / stretchable);

    final slots = <(double, double)>[];
    final barLines = <double>[];
    var x = musicX;
    for (final bar in bars) {
      x += Spacing.barPadStart * sp;
      final offsets = bar.onsets.keys.toList()..sort();
      for (final o in offsets) {
        final (before, after) = bar.onsets[o]!;
        x += before;
        slots.add((bar.index * score.beatsPerBar + o, x + sp * 0.65));
        x += after * stretch;
      }
      x += Spacing.barPadEnd * sp;
      barLines.add(x);
    }
    final xAt = {for (final (q, sx) in slots) q: sx};

    final elements = [
      for (final staff in score.staves)
        [
          for (final bar in bars)
            if (bar.index < staff.measures.length)
              for (final el in staff.measures[bar.index])
                _element(staff, el, xAt[el.start]!),
        ],
    ];

    final firstBar = bars.first.index;
    final endBar = bars.last.index + 1;
    return SystemLayout(
      firstBar: firstBar,
      endBar: endBar,
      top: top,
      height: height,
      staffTops: staffTops,
      headerX: headerX,
      musicX: musicX,
      right: barLines.isEmpty ? musicX : barLines.last,
      barLines: barLines,
      slots: slots,
      elements: elements,
      first: first,
      startQ: (firstBar * score.beatsPerBar).toDouble(),
      endQ: (endBar * score.beatsPerBar).toDouble(),
      nameBands: noteNames ? nameBands : null,
    );
  }

  ElementLayout _element(
    ScoreStaffEntity staff,
    ScoreElementEntity el,
    double x,
  ) {
    if (el.rest || el.notes.isEmpty) {
      return ElementLayout(element: el, x: x, heads: const [], stemUp: true);
    }
    final positions = [for (final n in el.notes) staff.position(n)];
    final lo = positions.reduce(math.min);
    final hi = positions.reduce(math.max);
    // The note farthest from the middle line decides the stem direction.
    final stemUp = (hi - 4) <= (4 - lo);

    // Seconds: the second head of a step goes on the other side of the stem.
    final order = [for (var i = 0; i < el.notes.length; i++) i]
      ..sort((a, b) => positions[a].compareTo(positions[b]));
    if (!stemUp) order.setAll(0, order.reversed.toList());
    final dx = List.filled(el.notes.length, 0.0);
    for (var k = 1; k < order.length; k++) {
      final i = order[k];
      final prev = order[k - 1];
      if ((positions[i] - positions[prev]).abs() == 1 && dx[prev] == 0) {
        dx[i] = (stemUp ? 1 : -1) * Spacing.headWidth * sp * 0.95;
      }
    }

    // Accidentals: top down, a new column when they would collide.
    final columns = List.filled(el.notes.length, 0);
    final lastInColumn = <int>[];
    final topDown = [for (var i = 0; i < el.notes.length; i++) i]
      ..sort((a, b) => positions[b].compareTo(positions[a]));
    for (final i in topDown) {
      if (el.notes[i].accidental.isEmpty) continue;
      var c = 0;
      while (c < lastInColumn.length && lastInColumn[c] - positions[i] < 6) {
        c++;
      }
      if (c == lastInColumn.length) {
        lastInColumn.add(positions[i]);
      } else {
        lastInColumn[c] = positions[i];
      }
      columns[i] = c;
    }

    return ElementLayout(
      element: el,
      x: x,
      stemUp: stemUp,
      heads: [
        for (var i = 0; i < el.notes.length; i++)
          HeadLayout(el.notes[i], positions[i], dx[i], columns[i]),
      ],
    );
  }

  /// Points every tie at the note it ends on, also across lines.
  void linkTies(List<SystemLayout> systems) {
    for (var s = 0; s < score.staves.length; s++) {
      ElementLayout? prev;
      SystemLayout? prevSystem;
      for (final system in systems) {
        for (final el in system.elements[s]) {
          if (prev != null && prev.heads.any((h) => h.note.tiesForward)) {
            if (prevSystem == system) {
              prev.tieToX = el.x;
            } else {
              prev.tieToX = prevSystem!.right;
              el.tieFromPreviousLine = true;
            }
          }
          prev = el;
          prevSystem = system;
        }
      }
    }
  }
}

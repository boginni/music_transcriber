import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../domain/dto/entities/transcription/score_entity.dart';
import 'score_colors.dart';
import 'score_layout.dart';

/// Bundled music font (clefs, rests, accidentals). See pubspec.yaml.
const musicFont = 'NotoMusic';

// ------------------------------------------------------------------ glyphs

/// Music symbols as text in [musicFont] (Unicode "Musical Symbols").
abstract final class _Glyph {
  static const gClef = '\u{1D11E}';
  static const fClef = '\u{1D122}';
  static const sharp = '♯';
  static const flat = '♭';
  static const natural = '♮';
  static const doubleSharp = '\u{1D12A}';
  static const doubleFlat = '\u{1D12B}';
  static const quarterRest = '\u{1D13D}';
  static const eighthRest = '\u{1D13E}';
  static const sixteenthRest = '\u{1D13F}';
  static const thirtySecondRest = '\u{1D140}';

  static String accidental(String a) => switch (a) {
    '#' => sharp,
    'b' => flat,
    'n' => natural,
    '##' => doubleSharp,
    'bb' => doubleFlat,
    _ => '',
  };
}

/// Draws [text] so that its ink's vertical anchor sits at [y]: glyphs in this
/// font sit on the baseline at different heights, so each call says which
/// fraction of the font size above the baseline should land on [y].
void _glyph(
  Canvas canvas,
  String text,
  double x,
  double y, {
  required double size,
  required Color color,
  double anchor = 0,
  bool alignRight = false,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: musicFont,
        fontSize: size,
        color: color,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  tp.paint(
    canvas,
    Offset(alignRight ? x - tp.width : x, y - baseline + anchor * size),
  );
}

/// "C♯", "Si♭": [names] are C..B in the user's language.
String noteName(List<String> names, ScoreNoteEntity note) {
  final sign = switch (note.alter) {
    1 => '♯',
    2 => '♯♯',
    -1 => '♭',
    -2 => '♭♭',
    _ => '',
  };
  return '${names[note.step]}$sign';
}

// ---------------------------------------------------------------- painting

/// Everything static on one line of music.
class SystemPainter extends CustomPainter {
  SystemPainter(
    this.layout,
    this.system, {
    required this.colors,
    this.noteNames,
  });

  final ScoreLayout layout;
  final SystemLayout system;
  final ScoreColors colors;

  /// C..B in the user's language (e.g. Dó..Si); null: no names.
  final List<String>? noteNames;

  Color get ink => colors.ink;

  ScoreEntity get score => layout.score;
  double get sp => layout.sp;

  double staffY(int staff, num position) =>
      system.staffTops[staff] + (8 - position) * sp / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = colors.lines
      ..strokeWidth = math.max(1, sp * 0.11);
    final thick = Paint()
      ..color = ink
      ..strokeWidth = math.max(1.5, sp * 0.16);

    _labels(canvas);
    _noteNames(canvas);
    for (var s = 0; s < score.staves.length; s++) {
      final top = system.staffTops[s];
      for (var l = 0; l < 5; l++) {
        final y = top + l * sp;
        canvas.drawLine(
          Offset(system.headerX, y),
          Offset(system.right, y),
          line,
        );
      }
      _header(canvas, s);
      for (final x in system.barLines) {
        canvas.drawLine(Offset(x, top), Offset(x, top + 4 * sp), line);
      }
    }
    // Lines joining the staves: at the start of the line, and through each
    // grand staff's bar lines.
    final first = system.staffTops.first;
    final last = system.staffTops.last + 4 * sp;
    canvas.drawLine(
      Offset(system.headerX, first),
      Offset(system.headerX, last),
      thick,
    );
    for (final group in score.groups.where((g) => g.length > 1)) {
      final gTop = system.staffTops[group.first];
      final gBottom = system.staffTops[group.last] + 4 * sp;
      for (final x in system.barLines) {
        canvas.drawLine(Offset(x, gTop), Offset(x, gBottom), line);
      }
      _brace(canvas, system.headerX - sp * 0.4, gTop, gBottom);
    }
    _barNumber(canvas);

    for (var s = 0; s < score.staves.length; s++) {
      final staff = score.staves[s];
      for (var b = system.firstBar; b < system.endBar; b++) {
        if (b >= staff.measures.length || staff.measures[b].isEmpty) {
          _wholeBarRest(canvas, s, b);
        }
      }
      for (final el in system.elements[s]) {
        if (el.element.rest || el.heads.isEmpty) {
          _rest(canvas, s, el);
        } else {
          drawNote(canvas, s, el, ink);
        }
      }
    }
  }

  /// Every head's name next to its staff (above it; below the lower staff
  /// of a grand staff), a chord's stacked highest on top like its heads.
  /// A note held over from before (tied) is named faded.
  void _noteNames(Canvas canvas) {
    if (noteNames == null || system.nameBands == null) {
      return;
    }
    for (var s = 0; s < score.staves.length; s++) {
      for (final el in system.elements[s]) {
        drawNoteNames(canvas, s, el);
      }
    }
  }

  /// [el]'s note names (see [_noteNames]); [color] instead of the part's
  /// (also for the tied ones), [scale]d about each name's center. Also used
  /// to light up the names of sounding notes.
  void drawNoteNames(
    Canvas canvas,
    int s,
    ElementLayout el, {
    Color? color,
    double scale = 1,
  }) {
    final names = noteNames;
    final bands = system.nameBands;
    if (names == null || names.length != 7 || bands == null) {
      return;
    }
    final band = bands[s];
    final notes = [...el.element.notes]
      ..sort((a, b) => b.diatonic.compareTo(a.diatonic));
    if (band == null || notes.isEmpty || el.heads.isEmpty) {
      return;
    }
    final row = sp * 1.25;
    final style = TextStyle(
      color: color ?? colors.part(score.staves[s].part),
      fontFamily: colors.fontFamily,
      fontSize: sp * 1.05 * scale,
      height: 1,
      fontWeight: FontWeight.w600,
    );
    final top = system.staffTops[s];
    // Right past the note's own head or stem, never into the staff.
    final positions = el.heads.map((h) => h.position);
    double y;
    if (band.below) {
      final low = staffY(s, positions.reduce(math.min));
      y = math.max(low + sp * (el.stemUp ? 1.0 : 3.8), top + sp * 4.6);
    } else {
      final high = staffY(s, positions.reduce(math.max));
      y =
          math.min(high - sp * (el.stemUp ? 3.8 : 1.0), top - sp * 0.6) -
          notes.length * row;
    }
    for (final n in notes) {
      final tp = TextPainter(
        text: TextSpan(
          text: noteName(names, n),
          style: n.tiedFromBefore && color == null
              ? style.copyWith(color: style.color?.withValues(alpha: 0.4))
              : style,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(el.x - tp.width / 2, y + (row - tp.height) / 2),
      );
      y += row;
    }
  }

  /// Just the parts' names (kept in view while scrolling sideways).
  void paintLabels(Canvas canvas) => _labels(canvas);

  /// Each part's name in its color (the mixer strip's).
  void _labels(Canvas canvas) {
    void label(int staff, String text, double centerY) {
      final style = TextStyle(
        color: colors.part(score.staves[staff].part),
        fontFamily: colors.fontFamily,
        fontSize: sp * 1.35,
        fontWeight: FontWeight.w600,
      );
      final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: system.headerX - sp * 1.2);
      tp.paint(
        canvas,
        Offset(system.headerX - sp * 1.2 - tp.width, centerY - tp.height / 2),
      );
    }

    final labelled = <int>{};
    for (final group in score.groups) {
      final staff = score.staves[group.first];
      final top = system.staffTops[group.first];
      final bottom = system.staffTops[group.last] + 4 * sp;
      // A grand staff is labelled once, with the instrument (not "RH").
      final text = group.length > 1
          ? staff.abbreviation.replaceAll(RegExp(r'\s*RH$'), '')
          : staff.abbreviation;
      label(group.first, text, (top + bottom) / 2);
      labelled.addAll(group);
    }
    for (var s = 0; s < score.staves.length; s++) {
      if (!labelled.contains(s)) {
        label(s, score.staves[s].abbreviation, system.staffTops[s] + 2 * sp);
      }
    }
  }

  void _brace(Canvas canvas, double x, double top, double bottom) {
    final mid = (top + bottom) / 2;
    final w = sp * 0.9;
    final path = Path()
      ..moveTo(x, top)
      ..cubicTo(x - w, top + sp, x, mid - sp * 1.5, x - w, mid)
      ..cubicTo(x, mid + sp * 1.5, x - w, bottom - sp, x, bottom)
      ..cubicTo(
        x - w * 1.6,
        bottom - sp,
        x - w * 0.3,
        mid + sp * 1.5,
        x - w,
        mid,
      )
      ..cubicTo(x - w * 0.3, mid - sp * 1.5, x - w * 1.6, top + sp, x, top)
      ..close();
    canvas.drawPath(path, Paint()..color = ink);
  }

  void _barNumber(Canvas canvas) {
    final tp = TextPainter(
      text: TextSpan(
        text: '${system.firstBar + 1}',
        style: TextStyle(
          color: ink.withValues(alpha: 0.6),
          fontSize: sp * 1.1,
          fontStyle: FontStyle.italic,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(system.headerX, system.staffTops.first - sp * 0.6 - tp.height),
    );
  }

  /// Clef, key signature and (first line) time signature.
  void _header(Canvas canvas, int s) {
    final staff = score.staves[s];
    final treble = staff.clef == ClefEntity.treble;
    var x = system.headerX + sp * 0.5;
    if (treble) {
      // The G clef's curl sits on the G line (position 2).
      _glyph(
        canvas,
        _Glyph.gClef,
        x,
        staffY(s, 2),
        size: sp * 4,
        color: ink,
        anchor: 0.25,
      );
    } else {
      // The F clef's dots straddle the F line (position 6).
      _glyph(
        canvas,
        _Glyph.fClef,
        x,
        staffY(s, 6),
        size: sp * 4,
        color: ink,
        anchor: 0.75,
      );
      if (staff.clef == ClefEntity.bass8vb) {
        _text(canvas, '8', x + sp * 1.1, staffY(s, -2.2), sp * 1.2);
      }
    }
    x += Spacing.clef * sp;

    // Standard key signature positions (half-spaces above the bottom line,
    // treble clef); bass clef is the same pattern a third lower.
    const sharpPos = [8, 5, 9, 6, 3, 7, 4];
    const flatPos = [4, 7, 3, 6, 2, 5, 1];
    final shift = treble ? 0 : -2;
    final n = score.sharps.abs();
    for (var i = 0; i < n; i++) {
      final p = (score.sharps > 0 ? sharpPos : flatPos)[i] + shift;
      _accidental(canvas, score.sharps > 0 ? '#' : 'b', x, staffY(s, p), ink);
      x += Spacing.keyAccidental * sp;
    }

    if (system.first) {
      final cx = x + sp * 1.1;
      _text(
        canvas,
        '${score.beatsPerBar}',
        cx,
        staffY(s, 6),
        sp * 2.4,
        bold: true,
      );
      _text(canvas, '4', cx, staffY(s, 2), sp * 2.4, bold: true);
    }
  }

  /// Plain text centered on (x, y).
  void _text(
    Canvas canvas,
    String text,
    double x,
    double y,
    double size, {
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: ink,
          fontSize: size,
          height: 1,
          fontWeight: bold ? FontWeight.w900 : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
  }

  /// [sign] with its center at (left edge [x], [y]).
  void _accidental(
    Canvas canvas,
    String sign,
    double x,
    double y,
    Color color, {
    bool alignRight = false,
  }) {
    // Flats' bowls sit low: their anchor is the bowl, not the glyph center.
    final anchor = sign.startsWith('b') ? 0.12 : 0.3;
    _glyph(
      canvas,
      _Glyph.accidental(sign),
      x,
      y,
      size: sp * 3.3,
      color: color,
      anchor: anchor,
      alignRight: alignRight,
    );
  }

  void _wholeBarRest(Canvas canvas, int s, int bar) {
    final i = bar - system.firstBar;
    final start = i == 0 ? system.musicX : system.barLines[i - 1];
    final cx = (start + system.barLines[i]) / 2;
    final y = staffY(s, 6);
    canvas.drawRect(
      Rect.fromLTWH(cx - sp * 0.6, y, sp * 1.2, sp * 0.5),
      Paint()..color = ink,
    );
  }

  void _rest(Canvas canvas, int s, ElementLayout el) {
    final e = el.element;
    final fullBar = e.offset == 0 && e.duration >= score.beatsPerBar;
    if (fullBar || e.type == 'whole') {
      final bar = (e.start / score.beatsPerBar).floor();
      _wholeBarRest(canvas, s, bar);
      return;
    }
    final paint = Paint()..color = ink;
    final x = el.x;
    switch (e.type) {
      case 'half':
        canvas.drawRect(
          Rect.fromLTWH(
            x - sp * 0.6,
            staffY(s, 4) - sp * 0.5,
            sp * 1.2,
            sp * 0.5,
          ),
          paint,
        );
      default:
        final glyph = switch (e.type) {
          'quarter' => _Glyph.quarterRest,
          'eighth' => _Glyph.eighthRest,
          '16th' => _Glyph.sixteenthRest,
          _ => _Glyph.thirtySecondRest,
        };
        _glyph(
          canvas,
          glyph,
          x - sp * 0.55,
          staffY(s, 4),
          size: sp * 4,
          color: ink,
          anchor: 0.5,
        );
    }
    _dots(canvas, s, el, x + sp, 5, ink);
  }

  void _dots(
    Canvas canvas,
    int s,
    ElementLayout el,
    double x,
    int position,
    Color color,
  ) {
    final p = position.isEven ? position + 1 : position; // dots sit in spaces
    for (var d = 0; d < el.element.dots; d++) {
      canvas.drawCircle(
        Offset(x + d * sp * 0.6, staffY(s, p)),
        sp * 0.17,
        Paint()..color = color,
      );
    }
  }

  /// A note or chord: ledger lines, heads, accidentals, stem, flags, dots,
  /// ties. Also used to recolor sounding notes.
  void drawNote(Canvas canvas, int s, ElementLayout el, Color color) {
    final e = el.element;
    final hw = Spacing.headWidth * sp;
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, sp * 0.12);

    // Ledger lines.
    final positions = el.heads.map((h) => h.position);
    final hi = positions.reduce(math.max);
    final lo = positions.reduce(math.min);
    for (var p = 10; p <= hi; p += 2) {
      final y = staffY(s, p);
      canvas.drawLine(
        Offset(el.x - hw * 0.85, y),
        Offset(el.x + hw * 0.85, y),
        stroke,
      );
    }
    for (var p = -2; p >= lo; p -= 2) {
      final y = staffY(s, p);
      canvas.drawLine(
        Offset(el.x - hw * 0.85, y),
        Offset(el.x + hw * 0.85, y),
        stroke,
      );
    }

    final hollow = e.type == 'half' || e.type == 'whole';
    for (final h in el.heads) {
      final c = Offset(el.x + h.dx, staffY(s, h.position));
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(-0.35);
      final oval = Rect.fromCenter(
        center: Offset.zero,
        width: hw * 0.92,
        height: sp * 0.82,
      );
      if (hollow) {
        canvas.drawOval(oval, stroke..strokeWidth = math.max(1, sp * 0.18));
      } else {
        canvas.drawOval(oval, fill);
      }
      canvas.restore();
      if (h.note.accidental.isNotEmpty) {
        final left = el.heads.any((o) => o.dx < 0) ? -hw : 0;
        _accidental(
          canvas,
          h.note.accidental,
          el.x - hw * 0.6 + left - h.accidentalColumn * sp * 1.1,
          c.dy,
          color,
          alignRight: true,
        );
      }
      _ties(canvas, s, el, h, c, color);
    }

    // Stem, reaching at least the middle line, and flags.
    if (e.type != 'whole') {
      final stemPaint = Paint()
        ..color = color
        ..strokeWidth = math.max(1, sp * 0.12);
      final sx = el.stemUp ? el.x + hw * 0.44 : el.x - hw * 0.44;
      final fromY = staffY(s, el.stemUp ? lo : hi);
      var toY =
          staffY(s, el.stemUp ? hi : lo) +
          (el.stemUp ? -1 : 1) * Spacing.stem * sp;
      final mid = staffY(s, 4);
      toY = el.stemUp ? math.min(toY, mid) : math.max(toY, mid);
      canvas.drawLine(Offset(sx, fromY), Offset(sx, toY), stemPaint);

      final flags = switch (e.type) {
        'eighth' => 1,
        '16th' => 2,
        '32nd' => 3,
        _ => 0,
      };
      for (var f = 0; f < flags; f++) {
        final dir = el.stemUp ? 1.0 : -1.0;
        final y0 = toY + dir * f * sp * 0.8;
        final path = Path()
          ..moveTo(sx, y0)
          ..cubicTo(
            sx + sp * 0.2,
            y0 + dir * sp * 1.0,
            sx + sp * 1.3,
            y0 + dir * sp * 1.2,
            sx + sp * 0.9,
            y0 + dir * sp * 2.6,
          )
          ..cubicTo(
            sx + sp * 1.1,
            y0 + dir * sp * 1.6,
            sx + sp * 0.4,
            y0 + dir * sp * 1.3,
            sx,
            y0 + dir * sp * 1.0,
          )
          ..close();
        canvas.drawPath(path, fill);
      }
    }

    final rightmost = el.heads.fold(0.0, (m, h) => math.max(m, h.dx));
    for (final h in el.heads) {
      _dots(
        canvas,
        s,
        el,
        el.x + rightmost + hw * 0.5 + sp * 0.45,
        h.position,
        color,
      );
    }
  }

  void _ties(
    Canvas canvas,
    int s,
    ElementLayout el,
    HeadLayout h,
    Offset c,
    Color color,
  ) {
    final hw = Spacing.headWidth * sp;
    // Ties curve away from the stem.
    final dir = el.stemUp ? 1.0 : -1.0;
    void arc(double x0, double x1) {
      if (x1 - x0 < sp * 0.5) return;
      final y = c.dy + dir * sp * 0.55;
      final bend = dir * math.min(sp * 1.2, (x1 - x0) * 0.18 + sp * 0.3);
      final path = Path()
        ..moveTo(x0, y)
        ..quadraticBezierTo((x0 + x1) / 2, y + bend, x1, y)
        ..quadraticBezierTo((x0 + x1) / 2, y + bend * 0.7, x0, y)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    if (h.note.tiesForward && el.tieToX != null) {
      arc(c.dx + hw * 0.4, el.tieToX! - hw * 0.5);
    }
    if (el.tieFromPreviousLine && h.note.tiedFromBefore) {
      arc(system.musicX - sp * 0.3, c.dx - hw * 0.5);
    }
  }

  @override
  bool shouldRepaint(SystemPainter old) =>
      old.system != system ||
      old.layout != layout ||
      old.colors != colors ||
      !listEquals(old.noteNames, noteNames);
}

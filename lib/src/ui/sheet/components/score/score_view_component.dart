import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../domain/dto/entities/transcription/score_entity.dart';
import '../../../../domain/dto/entities/transcription/timing_entity.dart';
import '../../../player/controllers/player_store.dart';
import 'score_colors.dart';
import 'score_layout.dart';
import 'system_painter.dart';

/// Sheet music drawn with widgets: one painted line of music ("system") per
/// row, or all of it on one line scrolling sideways ([horizontal]); a
/// playback cursor and the sounding notes highlighted, the part being played
/// kept in view, and a click anywhere seeks there.
class ScoreViewComponent extends StatefulWidget {
  const ScoreViewComponent({
    required this.score,
    required this.timing,
    required this.player,
    required this.onSeek,
    required this.partOrder,
    required this.allHiddenText,
    this.hiddenParts = const {},
    this.noteNames,
    this.staffSpace = 8,
    this.horizontal = false,
    this.follow = true,
    this.background,
    super.key,
  });

  /// While playing, scroll to keep the cursor in view.
  final bool follow;

  /// The whole score; [hiddenParts]' staves are left out.
  final ScoreEntity score;
  final Set<String> hiddenParts;

  /// Every part id in score order: sets each part's color.
  final List<String> partOrder;

  /// Shown when every part is hidden.
  final String allHiddenText;

  /// C..B in the user's language, to write each note's name above its
  /// staff; null: no names.
  final List<String>? noteNames;
  final TimingEntity timing;
  final PlayerStore player;
  final ValueChanged<Duration> onSeek;

  /// Zoom: pixels between two staff lines.
  final double staffSpace;

  /// All the music on one line, scrolling sideways (the parts' names stay
  /// in view).
  final bool horizontal;

  /// What the score is drawn on (behind the names kept in view).
  final Color? background;

  @override
  State<ScoreViewComponent> createState() => _ScoreViewComponentState();
}

class _ScoreViewComponentState extends State<ScoreViewComponent>
    with SingleTickerProviderStateMixin {
  ScoreEntity? _shown;

  /// The hidden parts the layout is made without (lags
  /// [ScoreViewComponent.hiddenParts] while a part fades out).
  late Set<String> _inEffect = widget.hiddenParts;

  /// Parts being hidden or shown: 0 on the sheet, 1 gone. Hiding fades the
  /// staff into the page, then closes the gap; showing does the reverse.
  Set<String> _moving = const {};
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  )..addStatusListener(_moved);
  ScoreLayout? _layout;
  List<GlobalKey> _systemKeys = const [];
  int _followed = -1;
  final _sideways = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.player.addListener(_follow);
  }

  @override
  void didUpdateWidget(ScoreViewComponent old) {
    super.didUpdateWidget(old);
    if (old.player != widget.player) {
      old.player.removeListener(_follow);
      widget.player.addListener(_follow);
    }
    final hidden = widget.hiddenParts;
    if (old.score != widget.score ||
        old.staffSpace != widget.staffSpace ||
        old.horizontal != widget.horizontal ||
        !listEquals(old.noteNames, widget.noteNames)) {
      _settle(hidden);
    } else if (!setEquals(old.hiddenParts, hidden)) {
      _animateTo(old.hiddenParts, hidden);
    }
  }

  /// No animation: the layout without [hidden] at once.
  void _settle(Set<String> hidden) {
    _move.stop();
    _moving = const {};
    _relayout(hidden);
  }

  void _relayout(Set<String> hidden) {
    _inEffect = hidden;
    _shown = null;
    _layout = null;
    _followed = -1;
  }

  void _animateTo(Set<String> before, Set<String> after) {
    final hiding = after.difference(before);
    final showing = before.difference(after);
    if (hiding.isNotEmpty && showing.isEmpty) {
      if (widget.score.withoutParts(after).staves.isEmpty) {
        return _settle(after); // nothing left to close the gap around
      }
      // Fade out on the layout that still has them, then drop them.
      _move.stop();
      _relayout(before);
      _moving = hiding;
      _move.forward(from: 0);
    } else if (showing.isNotEmpty && hiding.isEmpty) {
      // On the layout that has them, open the gap, then fade them in.
      _move.stop();
      _relayout(after);
      _moving = showing;
      _move.reverse(from: 1);
    } else {
      _settle(after);
    }
  }

  void _moved(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      setState(() {
        _moving = const {};
        _relayout(widget.hiddenParts);
      });
    } else if (status == AnimationStatus.dismissed) {
      setState(() => _moving = const {});
    }
  }

  /// Where [system]'s moving parts are, and how far along they are.
  _Collapse? _collapse(ScoreLayout layout, SystemLayout system) {
    if (_moving.isEmpty) {
      return null;
    }
    final staves = layout.score.staves;
    final tops = system.staffTops;
    final sp = layout.sp;
    // Halfway between a staff's bottom line and the next one's top line.
    double boundary(int i) => i == 0
        ? 0
        : i == tops.length
        ? system.height
        : (tops[i - 1] + 4 * sp + tops[i]) / 2;
    final bands = <(double, double)>[];
    for (var i = 0; i < staves.length; i++) {
      if (!_moving.contains(staves[i].part)) {
        continue;
      }
      var j = i;
      while (j + 1 < staves.length && _moving.contains(staves[j + 1].part)) {
        j++;
      }
      bands.add((boundary(i), boundary(j + 1)));
      i = j;
    }
    if (bands.isEmpty) {
      return null;
    }
    final t = _move.value;
    return _Collapse(
      bands: bands,
      fade: Curves.easeOut.transform((t / 0.45).clamp(0, 1)),
      shrink: Curves.easeInOut.transform(((t - 0.45) / 0.55).clamp(0, 1)),
    );
  }

  @override
  void dispose() {
    widget.player.removeListener(_follow);
    _move.dispose();
    _sideways.dispose();
    super.dispose();
  }

  ScoreLayout _layoutFor(double width) {
    final l = _layout;
    if (l != null && (widget.horizontal || l.width == width)) return l;
    final fresh = ScoreLayout.compute(
      _shown ??= widget.score.withoutParts(_inEffect),
      width,
      sp: widget.staffSpace,
      noteNames: widget.noteNames != null,
      singleLine: widget.horizontal,
    );
    _systemKeys = [for (final _ in fresh.systems) GlobalKey()];
    _followed = -1;
    return _layout = fresh;
  }

  /// While playing, scrolls the line under the cursor into view.
  void _follow() {
    final player = widget.player;
    final layout = _layout;
    if (layout == null || !player.state.playing || !widget.follow) {
      return;
    }
    if (widget.horizontal) {
      _followSideways(layout.systems.single, player);
      return;
    }
    final i = layout.systemAt(
      widget.timing.quartersAt(player.state.audibleSeconds),
    );
    if (i < 0 || i == _followed || i >= _systemKeys.length) {
      return;
    }
    _followed = i;
    final ctx = _systemKeys[i].currentContext;
    if (ctx == null) {
      return;
    }
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.1,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  /// Keeps the cursor in the left part of the view, scrolling ahead of it.
  void _followSideways(SystemLayout system, PlayerStore player) {
    if (!_sideways.hasClients) {
      return;
    }
    final x = system.cursorX(
      widget.timing.quartersAt(player.state.audibleSeconds),
    );
    final position = _sideways.position;
    final view = position.viewportDimension;
    final offset = position.pixels;
    if (x > offset + view * 0.15 && x < offset + view * 0.75) {
      return;
    }
    if (position.isScrollingNotifier.value) {
      return; // already on its way
    }
    _sideways.animateTo(
      (x - view * 0.25).clamp(0, position.maxScrollExtent),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  void _seek(SystemLayout system, Offset local) {
    final q = system.quartersNear(local.dx);
    if (q == null) {
      return;
    }
    final t = math.max(0.0, widget.timing.secondsAt(q));
    widget.onSeek(Duration(microseconds: (t * 1e6).round()));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scoreColors = ScoreColors.of(
      colors,
      widget.partOrder,
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
    );
    final paper = widget.background ?? colors.surface;
    return LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: _move,
        builder: (context, child) =>
            _build(constraints.maxWidth, scoreColors, colors, paper),
      ),
    );
  }

  Widget _build(
    double width,
    ScoreColors scoreColors,
    ColorScheme colors,
    Color paper,
  ) {
    final layout = _layoutFor(width);
    if (layout.score.staves.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          widget.allHiddenText,
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      );
    }
    if (widget.horizontal) {
      final system = layout.systems.single;
      final collapse = _collapse(layout, system);
      return SizedBox(
        height: system.height - (collapse?.gone ?? 0),
        child: Stack(
          children: [
            Scrollbar(
              controller: _sideways,
              child: SingleChildScrollView(
                controller: _sideways,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: layout.width,
                  child: _system(
                    layout,
                    system,
                    scoreColors,
                    paper,
                    collapse,
                  ),
                ),
              ),
            ),
            // The parts' names, kept in view.
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: system.headerX,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CollapsingPainter(
                    _LabelsPainter(
                      SystemPainter(layout, system, colors: scoreColors),
                      paper,
                    ),
                    collapse,
                    paper,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, system) in layout.systems.indexed)
          KeyedSubtree(
            key: _systemKeys[i],
            child: _system(
              layout,
              system,
              scoreColors,
              paper,
              _collapse(layout, system),
            ),
          ),
      ],
    );
  }

  /// One line of music: engraving, playback, and click-to-seek.
  Widget _system(
    ScoreLayout layout,
    SystemLayout system,
    ScoreColors scoreColors,
    Color paper,
    _Collapse? collapse,
  ) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _seek(system, d.localPosition),
      child: SizedBox(
        height: system.height - (collapse?.gone ?? 0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The engraving never changes while playing: cache it.
            RepaintBoundary(
              child: CustomPaint(
                painter: _CollapsingPainter(
                  SystemPainter(
                    layout,
                    system,
                    colors: scoreColors,
                    noteNames: widget.noteNames,
                  ),
                  collapse,
                  paper,
                ),
              ),
            ),
            CustomPaint(
              painter: _CollapsingPainter(
                _PlaybackPainter(
                  layout: layout,
                  timing: widget.timing,
                  system: system,
                  player: widget.player,
                  colors: scoreColors,
                  noteNames: widget.noteNames,
                ),
                collapse,
                paper,
                // Nothing plays on a staff on its way out or in.
                fadeBands: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabelsPainter extends CustomPainter {
  _LabelsPainter(this.system, this.background);

  final SystemPainter system;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    system.paintLabels(canvas);
  }

  @override
  bool shouldRepaint(_LabelsPainter old) =>
      system.shouldRepaint(old.system) || old.background != background;
}

/// The moving parts: cursor and highlighted sounding notes.
class _PlaybackPainter extends CustomPainter {
  _PlaybackPainter({
    required this.layout,
    required this.timing,
    required this.system,
    required this.player,
    required this.colors,
    List<String>? noteNames,
  }) : _notes = SystemPainter(
         layout,
         system,
         colors: colors,
         noteNames: noteNames,
       ),
       super(repaint: player);

  final ScoreLayout layout;
  final TimingEntity timing;
  final SystemLayout system;
  final PlayerStore player;
  final ScoreColors colors;
  final SystemPainter _notes;

  String part(int staff) => layout.score.staves[staff].part;

  @override
  void paint(Canvas canvas, Size size) {
    final t = player.state.audibleSeconds;
    if (t <= 0 && !player.state.playing) {
      return;
    }
    final q = timing.quartersAt(t);
    if (q < system.startQ || q >= system.endQ) {
      return;
    }

    final sp = layout.sp;
    final x = system.cursorX(q);
    final top = system.staffTops.first - sp * 1.5;
    final bottom = system.staffTops.last + sp * 5.5;
    // A faint band so the notes on it keep their contrast, and a crisp
    // line at its center for where playback is exactly.
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x - sp * 0.9, top, x + sp * 0.9, bottom),
          Radius.circular(sp * 0.5),
        ),
        Paint()..color = colors.sounding.withValues(alpha: 0.18),
      )
      ..drawLine(
        Offset(x, top),
        Offset(x, bottom),
        Paint()
          ..color = colors.sounding.withValues(alpha: 0.9)
          ..strokeWidth = math.max(1.5, sp * 0.18),
      );

    // In real time, whatever the speed: how long a struck note glows, and
    // how long a released one takes to fade back to ink.
    final glowFor = 0.3 * player.state.speed;
    final fadeFor = 0.25 * player.state.speed;
    final since = timing.quartersAt(math.max(0, t - fadeFor));
    for (var s = 0; s < system.elements.length; s++) {
      for (final el in system.elements[s]) {
        final e = el.element;
        if (e.rest || e.notes.isEmpty || e.start > q || e.end <= since) {
          continue;
        }
        final end = timing.secondsAt(e.end);
        if (t >= end) {
          final k = Curves.easeOutCubic.transform(
            ((t - end) / fadeFor).clamp(0, 1),
          );
          if (k < 1) {
            _notes.drawNote(
              canvas,
              s,
              el,
              Color.lerp(colors.sounding, colors.ink, k)!,
            );
            _notes.drawNoteNames(
              canvas,
              s,
              el,
              color: Color.lerp(colors.sounding, colors.part(part(s)), k),
            );
          }
          continue;
        }
        // Struck now: a glow on each new head (a note tied from before is
        // held, not struck: it stays lit without flashing again).
        final age = t - timing.secondsAt(e.start);
        var pop = 1.0;
        if (age < glowFor) {
          final glow = 1 - Curves.easeOutCubic.transform(age / glowFor);
          // Struck names grow a little, then settle (held ones don't).
          if (e.notes.any((n) => !n.tiedFromBefore)) {
            pop = 1 + 0.35 * glow;
          }
          final halo = Paint()
            ..color = colors.sounding.withValues(alpha: 0.6 * glow)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, sp * 0.7);
          for (final h in el.heads) {
            if (h.note.tiedFromBefore) {
              continue;
            }
            canvas.drawCircle(
              Offset(el.x + h.dx, _notes.staffY(s, h.position)),
              sp * (0.9 + 0.5 * (1 - glow)),
              halo,
            );
          }
        }
        _notes
          ..drawNote(canvas, s, el, colors.sounding)
          ..drawNoteNames(canvas, s, el, color: colors.sounding, scale: pop);
      }
    }
  }

  @override
  bool shouldRepaint(_PlaybackPainter old) =>
      old.system != system ||
      old.layout != layout ||
      old.player != player ||
      old.timing != timing;
}

/// Staves on their way off (or onto) the sheet: their [bands] (top, bottom
/// within the system) fade into the page, then close up.
class _Collapse {
  const _Collapse({
    required this.bands,
    required this.fade,
    required this.shrink,
  });

  final List<(double, double)> bands;

  /// 0..1: how faded / how closed up.
  final double fade;
  final double shrink;

  /// Height closed up so far.
  double get gone => shrink * bands.fold(0.0, (sum, b) => sum + b.$2 - b.$1);

  @override
  bool operator ==(Object other) =>
      other is _Collapse &&
      other.fade == fade &&
      other.shrink == shrink &&
      listEquals(other.bands, bands);

  @override
  int get hashCode => Object.hash(fade, shrink, bands.length);
}

/// Paints [inner] with [collapse]'s bands faded (painted over with the
/// [paper]) and then closed: everything below a band moves up as it shrinks.
class _CollapsingPainter extends CustomPainter {
  _CollapsingPainter(
    this.inner,
    this.collapse,
    this.paper, {
    this.fadeBands = true,
  }) : super(repaint: inner is _PlaybackPainter ? inner.player : null);

  final CustomPainter inner;
  final _Collapse? collapse;
  final Color paper;

  /// Draw the bands fading out (else leave them out).
  final bool fadeBands;

  @override
  void paint(Canvas canvas, Size size) {
    final c = collapse;
    if (c == null) {
      return inner.paint(canvas, size);
    }
    if (c.shrink == 0 && fadeBands) {
      inner.paint(canvas, size);
      final cover = Paint()..color = paper.withValues(alpha: c.fade);
      for (final (top, bottom) in c.bands) {
        canvas.drawRect(Rect.fromLTRB(0, top, size.width, bottom), cover);
      }
      return;
    }
    // The music between the bands, each piece moved up by what closed
    // above it.
    void piece(double from, double to, double up) {
      canvas
        ..save()
        ..translate(0, -up)
        ..clipRect(Rect.fromLTRB(0, from, size.width, to));
      inner.paint(canvas, size);
      canvas.restore();
    }

    var from = 0.0;
    var up = 0.0;
    for (final (top, bottom) in c.bands) {
      piece(from, top, up);
      up += (bottom - top) * c.shrink;
      from = bottom;
    }
    piece(from, size.height + up, up);
  }

  @override
  bool shouldRepaint(_CollapsingPainter old) =>
      old.collapse != collapse ||
      old.paper != paper ||
      inner.shouldRepaint(old.inner);
}

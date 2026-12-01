import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../domain/dto/entities/transcription/score_entity.dart';
import '../../../../domain/dto/entities/transcription/timing_entity.dart';
import '../../controllers/player_store.dart';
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
    this.background,
    super.key,
  });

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

class _ScoreViewComponentState extends State<ScoreViewComponent> {
  ScoreEntity? _shown;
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
    if (old.score != widget.score ||
        old.staffSpace != widget.staffSpace ||
        old.horizontal != widget.horizontal ||
        !setEquals(old.hiddenParts, widget.hiddenParts) ||
        !listEquals(old.noteNames, widget.noteNames)) {
      _shown = null;
      _layout = null;
      _followed = -1;
    }
  }

  @override
  void dispose() {
    widget.player.removeListener(_follow);
    _sideways.dispose();
    super.dispose();
  }

  ScoreLayout _layoutFor(double width) {
    final l = _layout;
    if (l != null && (widget.horizontal || l.width == width)) return l;
    final fresh = ScoreLayout.compute(
      _shown ??= widget.score.withoutParts(widget.hiddenParts),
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
    if (layout == null || !player.playing) {
      return;
    }
    if (widget.horizontal) {
      _followSideways(layout.systems.single, player);
      return;
    }
    final i = layout.systemAt(
      widget.timing.quartersAt(player.audibleSeconds),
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
    final x = system.cursorX(widget.timing.quartersAt(player.audibleSeconds));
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _layoutFor(constraints.maxWidth);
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
          return SizedBox(
            height: system.height,
            child: Stack(
              children: [
                Scrollbar(
                  controller: _sideways,
                  child: SingleChildScrollView(
                    controller: _sideways,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: layout.width,
                      child: _system(layout, system, scoreColors, colors),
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
                      painter: _LabelsPainter(
                        SystemPainter(layout, system, colors: scoreColors),
                        widget.background ?? colors.surface,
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
                child: _system(layout, system, scoreColors, colors),
              ),
          ],
        );
      },
    );
  }

  /// One line of music: engraving, playback, and click-to-seek.
  Widget _system(
    ScoreLayout layout,
    SystemLayout system,
    ScoreColors scoreColors,
    ColorScheme colors,
  ) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _seek(system, d.localPosition),
      child: SizedBox(
        height: system.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The engraving never changes while playing: cache it.
            RepaintBoundary(
              child: CustomPaint(
                painter: SystemPainter(
                  layout,
                  system,
                  colors: scoreColors,
                  noteNames: widget.noteNames,
                ),
              ),
            ),
            CustomPaint(
              painter: _PlaybackPainter(
                layout: layout,
                timing: widget.timing,
                system: system,
                player: widget.player,
                colors: scoreColors,
                cursorColor: colors.primary,
                noteColor: colors.primary,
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
    required ScoreColors colors,
    required this.cursorColor,
    required this.noteColor,
  }) : _notes = SystemPainter(layout, system, colors: colors),
       super(repaint: player);

  final ScoreLayout layout;
  final TimingEntity timing;
  final SystemLayout system;
  final PlayerStore player;
  final Color cursorColor;
  final Color noteColor;
  final SystemPainter _notes;

  @override
  void paint(Canvas canvas, Size size) {
    final t = player.audibleSeconds;
    if (t <= 0 && !player.playing) {
      return;
    }
    final q = timing.quartersAt(t);
    if (q < system.startQ || q >= system.endQ) {
      return;
    }

    final sp = layout.sp;
    final x = system.cursorX(q);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          x - sp * 0.4,
          system.staffTops.first - sp * 1.5,
          x + sp * 0.4,
          system.staffTops.last + sp * 5.5,
        ),
        Radius.circular(sp * 0.4),
      ),
      Paint()..color = cursorColor.withValues(alpha: 0.35),
    );

    for (var s = 0; s < system.elements.length; s++) {
      for (final el in system.elements[s]) {
        final e = el.element;
        if (e.rest || e.notes.isEmpty || e.start > q || e.end <= q) {
          continue;
        }
        _notes.drawNote(canvas, s, el, noteColor);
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

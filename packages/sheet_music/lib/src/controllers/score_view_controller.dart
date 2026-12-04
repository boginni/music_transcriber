import 'dart:math' as math;

import 'package:flutter/animation.dart';

import '../entities/collapse_entity.dart';
import '../entities/note_mark_entity.dart';
import '../entities/parts_transition_entity.dart';
import '../entities/playback_frame_entity.dart';
import '../entities/score_entity.dart';
import '../entities/score_playhead.dart';
import '../entities/score_view_options_entity.dart';
import '../entities/scroll_target_entity.dart';
import '../entities/timing_entity.dart';
import '../layout/score_layout.dart';
import 'score_playback_store.dart';
import 'score_view_store.dart';

class ScoreViewController {
  const ScoreViewController({required this.store, required this.playback});

  final ScoreViewStore store;
  final ScorePlaybackStore playback;

  // A new score keeps the width already known, so it shows at once.
  void load(
    ScoreEntity score,
    TimingEntity timing, {
    ScoreViewOptionsEntity options = const ScoreViewOptionsEntity(),
  }) {
    _relayout(
      score: score,
      timing: timing,
      options: options,
      without: options.hiddenParts,
      transition: null,
    );
    playback
      ..frame = PlaybackFrameEntity.none
      ..followed = -1;
  }

  void setOptions(ScoreViewOptionsEntity options) {
    final score = store.score;
    if (score == null) {
      return;
    }
    final previous = store.options;
    final before = previous.hiddenParts;
    final after = options.hiddenParts;
    final hiding = after.difference(before);
    final showing = before.difference(after);

    if (options.engravesDifferently(previous) ||
        (hiding.isNotEmpty && showing.isNotEmpty)) {
      return _settle(options);
    }
    if (hiding.isNotEmpty) {
      if (score.withoutParts(after).staves.isEmpty) {
        return _settle(options); // nothing left to close the gap around
      }
      // Fade out on the layout that still has them, then drop them.
      return _relayout(
        options: options,
        without: before,
        transition: PartsTransitionEntity(parts: hiding, hiding: true),
      );
    }
    if (showing.isNotEmpty) {
      // On the layout that has them, open the gap, then fade them in.
      return _relayout(
        options: options,
        without: after,
        transition: PartsTransitionEntity(parts: showing, hiding: false),
      );
    }
    store.update(options: options);
  }

  // The view's width: the layout is made again when it changes (a single
  // sideways line doesn't depend on it).
  void resize(double width) {
    final layout = store.layout;
    if (layout != null && (store.options.horizontal || layout.width == width)) {
      return;
    }
    _relayout(
      width: width,
      without: store.laidOutWithout,
      transition: store.transition,
    );
  }

  void startParts() => _updateTransition((t) => t.copyWith(started: true));

  void moveParts(double time) =>
      _updateTransition((t) => t.copyWith(time: time));

  // The transition ran its course: hidden parts leave the layout.
  void settleParts() {
    final transition = store.transition;
    if (transition == null) {
      return;
    }
    if (transition.hiding) {
      return _settle(store.options);
    }
    store.update(transition: () => null, collapses: const []);
  }

  // Where the playhead is, drawn on the sheet.
  void showPlayhead(ScorePlayhead playhead) {
    final frame = _frame(playhead);
    if (frame != playback.frame) {
      playback.frame = frame;
    }
  }

  // Where to scroll to keep the playhead in view, when it needs to move.
  ScrollTargetEntity? follow(
    ScorePlayhead playhead, {
    SidewaysViewportEntity? sideways,
  }) {
    final layout = store.layout;
    final timing = store.timing;
    if (layout == null ||
        timing == null ||
        !playhead.playing ||
        !store.options.follow) {
      return null;
    }
    final quarters = timing.quartersAt(playhead.seconds);
    if (store.options.horizontal) {
      return _followSideways(layout.systems.single, quarters, sideways);
    }
    final i = layout.systemAt(quarters);
    if (i < 0 || i == playback.followed) {
      return null;
    }
    playback.followed = i;
    return ScrollTargetEntity.system(i);
  }

  // The time at `dx` pixels across line `system`, or null off the music.
  Duration? seekAt(int system, double dx) {
    final timing = store.timing;
    final q = store.layout?.systems.elementAtOrNull(system)?.quartersNear(dx);
    if (timing == null || q == null) {
      return null;
    }
    final t = math.max(0.0, timing.secondsAt(q));
    return Duration(microseconds: (t * 1e6).round());
  }

  ScrollSidewaysEntity? _followSideways(
    SystemLayout system,
    double quarters,
    SidewaysViewportEntity? view,
  ) {
    if (view == null || view.moving) {
      return null;
    }
    final x = system.cursorX(quarters);
    if (x > view.offset + view.extent * 0.15 &&
        x < view.offset + view.extent * 0.75) {
      return null;
    }
    return ScrollSidewaysEntity(
      (x - view.extent * 0.25).clamp(0, math.max(0, view.maxOffset)),
    );
  }

  PlaybackFrameEntity _frame(ScorePlayhead playhead) {
    final layout = store.layout;
    final timing = store.timing;
    final t = playhead.seconds;
    if (layout == null || timing == null || (t <= 0 && !playhead.playing)) {
      return PlaybackFrameEntity.none;
    }
    final q = timing.quartersAt(t);
    final index = layout.systemAt(q);
    if (index < 0 || q >= layout.systems[index].endQ) {
      return PlaybackFrameEntity.none;
    }
    final system = layout.systems[index];

    // In real time, whatever the speed: how long a struck note glows, and
    // how long a released one takes to fade back to ink.
    final glowFor = 0.3 * playhead.speed;
    final fadeFor = 0.25 * playhead.speed;
    final since = timing.quartersAt(math.max(0, t - fadeFor));
    final marks = <NoteMarkEntity>[];
    for (final (s, staff) in system.elements.indexed) {
      for (final (i, el) in staff.indexed) {
        final e = el.element;
        if (e.rest || e.notes.isEmpty || e.start > q || e.end <= since) {
          continue;
        }
        final end = timing.secondsAt(e.end);
        if (t >= end) {
          final fade = Curves.easeOutCubic.transform(
            ((t - end) / fadeFor).clamp(0, 1),
          );
          if (fade < 1) {
            marks.add(NoteMarkEntity(staff: s, element: i, fade: fade));
          }
          continue;
        }
        // Struck now: a glow on each new head (a note tied from before is
        // held, not struck: it stays lit without flashing again). Struck
        // names grow a little, then settle.
        final age = t - timing.secondsAt(e.start);
        final glow = age < glowFor
            ? 1 - Curves.easeOutCubic.transform(age / glowFor)
            : 0.0;
        final struck = e.notes.any((n) => !n.tiedFromBefore);
        marks.add(
          NoteMarkEntity(
            staff: s,
            element: i,
            glow: glow,
            pop: struck ? 1 + 0.35 * glow : 1,
          ),
        );
      }
    }
    return PlaybackFrameEntity(system: index, quarters: q, marks: marks);
  }

  void _settle(ScoreViewOptionsEntity options) => _relayout(
    options: options,
    without: options.hiddenParts,
    transition: null,
  );

  // Lays out again with whatever is given, and stores it all at once.
  void _relayout({
    ScoreEntity? score,
    TimingEntity? timing,
    ScoreViewOptionsEntity? options,
    double? width,
    required Set<String> without,
    required PartsTransitionEntity? transition,
  }) {
    final shown = score ?? store.score;
    final across = width ?? store.width;
    final view = options ?? store.options;
    final layout = shown == null || across == null
        ? null
        : ScoreLayout.compute(
            shown.withoutParts(without),
            across,
            sp: view.staffSpace,
            noteNames: view.noteNames != null,
            singleLine: view.horizontal,
          );
    playback.followed = -1;
    store.update(
      score: score,
      timing: timing,
      options: options,
      width: width,
      laidOutWithout: without,
      layout: () => layout,
      transition: () => transition,
      collapses: layout == null ? const [] : _collapses(layout, transition),
    );
  }

  void _updateTransition(
    PartsTransitionEntity Function(PartsTransitionEntity t) change,
  ) {
    final transition = store.transition;
    if (transition == null) {
      return;
    }
    final next = change(transition);
    final layout = store.layout;
    store.update(
      transition: () => next,
      collapses: layout == null ? const [] : _collapses(layout, next),
    );
  }

  static List<CollapseEntity?> _collapses(
    ScoreLayout layout,
    PartsTransitionEntity? transition,
  ) {
    if (transition == null) {
      return const [];
    }
    return [
      for (final system in layout.systems)
        _collapse(layout, system, transition),
    ];
  }

  static CollapseEntity? _collapse(
    ScoreLayout layout,
    SystemLayout system,
    PartsTransitionEntity transition,
  ) {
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
      if (!transition.parts.contains(staves[i].part)) {
        continue;
      }
      var j = i;
      while (j + 1 < staves.length &&
          transition.parts.contains(staves[j + 1].part)) {
        j++;
      }
      bands.add((boundary(i), boundary(j + 1)));
      i = j;
    }
    if (bands.isEmpty) {
      return null;
    }
    const share = PartsTransitionEntity.fadeShare;
    final gone = transition.gone;
    return CollapseEntity(
      bands: bands,
      fade: Curves.easeOut.transform((gone / share).clamp(0, 1)),
      shrink: Curves.easeInOut.transform(
        ((gone - share) / (1 - share)).clamp(0, 1),
      ),
    );
  }
}

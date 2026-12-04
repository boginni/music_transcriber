import 'package:flutter/material.dart';

import '../components/score_all_hidden_component.dart';
import '../components/score_line_component.dart';
import '../components/score_lines_component.dart';
import '../controllers/score_view_controller.dart';
import '../entities/parts_transition_entity.dart';
import '../entities/score_colors.dart';
import '../entities/score_playhead.dart';
import '../entities/scroll_target_entity.dart';

// Shows what ScoreViewController puts in its stores. Holds only plumbing:
// the animation that moves parts in and out, the sideways scroll and a key
// per line; it passes the playhead, the width and taps to the controller.
class ScoreView extends StatefulWidget {
  const ScoreView({
    super.key,
    required this.controller,
    required this.playhead,
    required this.colors,
    required this.onSeek,
    required this.allHiddenText,
  });

  final ScoreViewController controller;
  final ScorePlayhead playhead;
  final ScoreColors colors;
  final ValueChanged<Duration> onSeek;
  final String allHiddenText;

  @override
  State<ScoreView> createState() => _ScoreViewState();
}

class _ScoreViewState extends State<ScoreView>
    with SingleTickerProviderStateMixin {
  ScoreViewController get controller => widget.controller;

  late final _parts = AnimationController(
    vsync: this,
    duration: PartsTransitionEntity.duration,
  );
  final _sideways = ScrollController();
  final _lineKeys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _parts
      ..addListener(_onPartsMoved)
      ..addStatusListener(_onPartsDone);
    controller.store.addListener(_onStore);
    widget.playhead.addListener(_onPlayhead);
  }

  @override
  void didUpdateWidget(ScoreView old) {
    super.didUpdateWidget(old);
    if (old.controller.store != controller.store) {
      old.controller.store.removeListener(_onStore);
      controller.store.addListener(_onStore);
    }
    if (old.playhead != widget.playhead) {
      old.playhead.removeListener(_onPlayhead);
      widget.playhead.addListener(_onPlayhead);
    }
  }

  @override
  void dispose() {
    controller.store.removeListener(_onStore);
    widget.playhead.removeListener(_onPlayhead);
    _parts.dispose();
    _sideways.dispose();
    super.dispose();
  }

  void _onPartsMoved() => controller.moveParts(_parts.value);

  void _onPartsDone(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      controller.settleParts();
    }
  }

  void _onStore() {
    final transition = controller.store.transition;
    if (transition == null) {
      _parts.stop();
    } else if (!transition.started) {
      controller.startParts();
      _parts.forward(from: 0);
    }
    controller.showPlayhead(widget.playhead);
  }

  void _onPlayhead() {
    controller.showPlayhead(widget.playhead);
    final target = controller.follow(
      widget.playhead,
      sideways: _sideways.hasClients
          ? SidewaysViewportEntity(
              offset: _sideways.position.pixels,
              extent: _sideways.position.viewportDimension,
              maxOffset: _sideways.position.maxScrollExtent,
              moving: _sideways.position.isScrollingNotifier.value,
            )
          : null,
    );
    switch (target) {
      case ScrollToSystemEntity(:final index):
        final context = _lineKey(index).currentContext;
        if (context != null) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.1,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
          );
        }
      case ScrollSidewaysEntity(:final offset):
        _sideways.animateTo(
          offset,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      case null:
    }
  }

  void _onSeek(int system, double dx) {
    if (controller.seekAt(system, dx) case final at?) {
      widget.onSeek(at);
    }
  }

  GlobalKey _lineKey(int system) {
    while (_lineKeys.length <= system) {
      _lineKeys.add(GlobalKey());
    }
    return _lineKeys[system];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            controller.resize(constraints.maxWidth);
          }
        });
        return ListenableBuilder(
          listenable: controller.store,
          builder: (context, child) {
            final store = controller.store;
            final layout = store.layout;
            if (layout == null) {
              return const SizedBox.shrink();
            }
            if (store.allHidden) {
              return ScoreAllHiddenComponent(
                text: widget.allHiddenText,
                colors: widget.colors,
              );
            }
            if (store.options.horizontal) {
              return ScoreLineComponent(
                layout: layout,
                collapse: store.collapseOf(0),
                scroll: _sideways,
                colors: widget.colors,
                playback: controller.playback,
                noteNames: store.options.noteNames,
                onTapAt: (dx) => _onSeek(0, dx),
              );
            }
            return ScoreLinesComponent(
              layout: layout,
              collapseOf: store.collapseOf,
              lineKeys: _lineKey,
              colors: widget.colors,
              playback: controller.playback,
              noteNames: store.options.noteNames,
              onTapAt: _onSeek,
            );
          },
        );
      },
    );
  }
}

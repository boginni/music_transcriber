import 'package:flutter/foundation.dart';

import '../entities/collapse_entity.dart';
import '../entities/parts_transition_entity.dart';
import '../entities/score_entity.dart';
import '../entities/score_view_options_entity.dart';
import '../entities/timing_entity.dart';
import '../layout/score_layout.dart';

class ScoreViewStore extends ChangeNotifier {
  ScoreEntity? _score;
  TimingEntity? _timing;
  ScoreViewOptionsEntity _options = const ScoreViewOptionsEntity();
  Set<String> _laidOutWithout = const {};
  double? _width;
  ScoreLayout? _layout;
  PartsTransitionEntity? _transition;
  List<CollapseEntity?> _collapses = const [];

  ScoreEntity? get score => _score;

  TimingEntity? get timing => _timing;

  ScoreViewOptionsEntity get options => _options;

  // The hidden parts the layout is made without. It lags
  // options.hiddenParts while parts fade out.
  Set<String> get laidOutWithout => _laidOutWithout;

  // The view's width; null until it has been laid out once.
  double? get width => _width;

  // Null until there are a score and a width.
  ScoreLayout? get layout => _layout;

  PartsTransitionEntity? get transition => _transition;

  // Per line of the layout, while a transition runs.
  List<CollapseEntity?> get collapses => _collapses;

  bool get allHidden => _layout?.score.staves.isEmpty ?? false;

  CollapseEntity? collapseOf(int system) =>
      system < _collapses.length ? _collapses[system] : null;

  // Changes what is given, then tells listeners once.
  void update({
    ScoreEntity? score,
    TimingEntity? timing,
    ScoreViewOptionsEntity? options,
    Set<String>? laidOutWithout,
    double? width,
    ScoreLayout? Function()? layout,
    PartsTransitionEntity? Function()? transition,
    List<CollapseEntity?>? collapses,
  }) {
    _score = score ?? _score;
    _timing = timing ?? _timing;
    _options = options ?? _options;
    _laidOutWithout = laidOutWithout ?? _laidOutWithout;
    _width = width ?? _width;
    _layout = layout == null ? _layout : layout();
    _transition = transition == null ? _transition : transition();
    _collapses = collapses ?? _collapses;
    notifyListeners();
  }
}

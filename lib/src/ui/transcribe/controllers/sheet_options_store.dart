import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';

/// Which parts go on the sheet and whether it is simplified (the sheet
/// options bar). Applying them rebuilds the sheet from the saved notes.
class SheetOptionsStore extends ChangeNotifier
    implements ValueListenable<SheetOptionsStore> {
  @override
  SheetOptionsStore get value => this;

  SheetEntity? _sheet;
  final Set<String> _selection = {};
  bool _simplify = true;

  Set<String> get selection => Set.unmodifiable(_selection);

  bool get simplify => _simplify;

  /// Each note's name written above its staff (drawn by the app: applies
  /// at once, no rebuild).
  bool _noteNames = false;

  bool get noteNames => _noteNames;

  /// Zoom steps of the sheet (1: 8 px between staff lines).
  static const zooms = [0.6, 0.75, 0.9, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];
  int _zoom = zooms.indexOf(1.0);

  double get zoom => zooms[_zoom];

  bool get canZoomIn => _zoom < zooms.length - 1;

  bool get canZoomOut => _zoom > 0;

  void zoomIn() => _setZoom(_zoom + 1);

  void zoomOut() => _setZoom(_zoom - 1);

  void resetZoom() => _setZoom(zooms.indexOf(1.0));

  void _setZoom(int index) {
    _zoom = index.clamp(0, zooms.length - 1);
    notifyListeners();
  }

  /// Parts muted in the mixer are left off the sheet too.
  bool _hideMuted = false;

  bool get hideMuted => _hideMuted;

  set hideMuted(bool value) {
    _hideMuted = value;
    notifyListeners();
  }

  /// The instruments panel leaves out the tracks that are off.
  bool _hideDisabled = false;

  bool get hideDisabled => _hideDisabled;

  set hideDisabled(bool value) {
    _hideDisabled = value;
    notifyListeners();
  }

  /// While playing, keep the cursor in view (else scroll freely).
  bool _follow = true;

  bool get follow => _follow;

  set follow(bool value) {
    _follow = value;
    notifyListeners();
  }

  /// All the music on one line scrolling sideways, instead of pages.
  bool _horizontal = false;

  bool get horizontal => _horizontal;

  set horizontal(bool value) {
    _horizontal = value;
    notifyListeners();
  }

  /// How wide the pages are (wide displays fit more bars per line).
  SheetWidth _width = SheetWidth.normal;

  SheetWidth get width => _width;

  set width(SheetWidth value) {
    _width = value;
    notifyListeners();
  }

  set noteNames(bool value) {
    _noteNames = value;
    notifyListeners();
  }

  set simplify(bool value) {
    _simplify = value;
    notifyListeners();
  }

  /// Post-processing steps the server offers (empty: none, or offline).
  List<StepEntity> _availableSteps = const [];

  List<StepEntity> get availableSteps => _availableSteps;

  set availableSteps(List<StepEntity> value) {
    _availableSteps = value;
    notifyListeners();
  }

  /// Starts from what [sheet] shows.
  void reset(SheetEntity sheet) {
    if (sheet.id != _sheet?.id) {
      _hidden.clear(); // a re-scored sheet keeps what was hidden
    }
    _sheet = sheet;
    _selection
      ..clear()
      ..addAll(sheet.includedParts.map((p) => p.id));
    _simplify = sheet.simplify;
    notifyListeners();
  }

  /// Parts on the sheet but hidden from view (the eye in the mixer); they
  /// still play.
  final Set<String> _hidden = {};

  Set<String> get hiddenParts => Set.unmodifiable(_hidden);

  void setHidden(String id, {required bool hidden}) {
    hidden ? _hidden.add(id) : _hidden.remove(id);
    notifyListeners();
  }

  void setPart(String id, {required bool selected}) {
    selected ? _selection.add(id) : _selection.remove(id);
    notifyListeners();
  }

  /// Whether applying would change the sheet.
  bool get changed {
    final sheet = _sheet;
    if (sheet == null) {
      return false;
    }
    final included = sheet.includedParts.map((p) => p.id).toSet();
    return _simplify != sheet.simplify ||
        included.length != _selection.length ||
        !included.containsAll(_selection);
  }

  /// Selected parts in score order (regardless of click order).
  List<String> get orderedSelection => [
    for (final p in _sheet?.parts ?? const <SheetPartEntity>[])
      if (_selection.contains(p.id)) p.id,
  ];
}

/// How wide the sheet's pages are.
enum SheetWidth {
  normal(1100),
  wide(1700),
  full(double.infinity);

  const SheetWidth(this.maxWidth);

  final double maxWidth;
}

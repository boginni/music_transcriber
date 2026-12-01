import 'package:flutter/foundation.dart';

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

  set noteNames(bool value) {
    _noteNames = value;
    notifyListeners();
  }

  set simplify(bool value) {
    _simplify = value;
    notifyListeners();
  }

  /// Starts from what [sheet] shows.
  void reset(SheetEntity sheet) {
    _sheet = sheet;
    _selection
      ..clear()
      ..addAll(sheet.includedParts.map((p) => p.id));
    _simplify = sheet.simplify;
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

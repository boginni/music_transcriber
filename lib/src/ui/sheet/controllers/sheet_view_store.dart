import 'package:flutter/foundation.dart';

import 'note_naming_enum.dart';
import 'sheet_panel_enum.dart';
import 'sheet_width_enum.dart';

class SheetViewStore extends ChangeNotifier
    implements ValueListenable<SheetViewStoreState> {
  SheetViewStoreState _state = const SheetViewStoreState.initial();

  SheetViewStoreState get state => _state;

  set state(SheetViewStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  SheetViewStoreState get value => _state;
}

final class SheetViewStoreState {
  const SheetViewStoreState({
    this.panel = SheetPanelEnum.instruments,
    this.noteNames = false,
    this.naming = NoteNamingEnum.letters,
    this.zoomIndex = defaultZoomIndex,
    this.follow = true,
    this.horizontal = false,
    this.width = SheetWidthEnum.normal,
    this.hideMuted = false,
    this.hideDisabled = false,
    this.hiddenParts = const {},
    this.mutedParts = const {},
    this.letterNames = const ['C', 'D', 'E', 'F', 'G', 'A', 'B'],
    this.solfegeNames = const ['Do', 'Re', 'Mi', 'Fa', 'Sol', 'La', 'Si'],
  });

  const SheetViewStoreState.initial() : this();

  /// Pixels between staff lines at 100%: big enough for crisp heads and
  /// symbols on a 1x screen.
  static const baseStaffSpace = 10.0;

  static const zooms = [0.6, 0.75, 0.9, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];
  static const defaultZoomIndex = 3;

  final SheetPanelEnum? panel;
  final bool noteNames;
  final NoteNamingEnum naming;
  final int zoomIndex;
  final bool follow;
  final bool horizontal;
  final SheetWidthEnum width;
  final bool hideMuted;
  final bool hideDisabled;
  final Set<String> hiddenParts;
  final Set<String> mutedParts;

  /// The seven note names, C to B, in the app's language.
  final List<String> letterNames;
  final List<String> solfegeNames;

  double get zoom => zooms[zoomIndex];

  double get staffSpace => baseStaffSpace * zoom;

  List<String>? get shownNoteNames => noteNames
      ? switch (naming) {
          NoteNamingEnum.letters => letterNames,
          NoteNamingEnum.solfege => solfegeNames,
        }
      : null;

  bool get canZoomIn => zoomIndex < zooms.length - 1;

  bool get canZoomOut => zoomIndex > 0;

  Set<String> get hiddenOnSheet => {
    ...hiddenParts,
    if (hideMuted) ...mutedParts,
  };

  SheetViewStoreState copyWith({
    SheetPanelEnum? Function()? panel,
    bool? noteNames,
    NoteNamingEnum? naming,
    int? zoomIndex,
    bool? follow,
    bool? horizontal,
    SheetWidthEnum? width,
    bool? hideMuted,
    bool? hideDisabled,
    Set<String>? hiddenParts,
    Set<String>? mutedParts,
    List<String>? letterNames,
    List<String>? solfegeNames,
  }) {
    return SheetViewStoreState(
      panel: panel == null ? this.panel : panel(),
      noteNames: noteNames ?? this.noteNames,
      naming: naming ?? this.naming,
      zoomIndex: (zoomIndex ?? this.zoomIndex).clamp(0, zooms.length - 1),
      follow: follow ?? this.follow,
      horizontal: horizontal ?? this.horizontal,
      width: width ?? this.width,
      hideMuted: hideMuted ?? this.hideMuted,
      hideDisabled: hideDisabled ?? this.hideDisabled,
      hiddenParts: hiddenParts ?? this.hiddenParts,
      mutedParts: mutedParts ?? this.mutedParts,
      letterNames: letterNames ?? this.letterNames,
      solfegeNames: solfegeNames ?? this.solfegeNames,
    );
  }
}

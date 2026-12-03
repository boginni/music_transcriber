import 'package:flutter/material.dart';

/// The sheet in the app's colors (not paper): ink and staff lines from the
/// color scheme, and one color per part for its label, matching the
/// mixer's strips.
class ScoreColors {
  const ScoreColors({
    required this.ink,
    required this.lines,
    required this.parts,
    this.paper = const Color(0xFFFCFBF8),
    this.playhead = const Color(0xFF1971C2),
    this.sounding = const Color(0xFFE03131),
    this.fontFamily,
  });

  /// The sheet from the app's Material scheme, always dark: a pitch-black
  /// page, the notes in a softer light grey (pure white glares on black),
  /// outline-colored staff lines, and the notes sounding now in a vibrant
  /// variant of the primary color, over a faint primary playhead.
  factory ScoreColors.of(
    ColorScheme scheme,
    List<String> partIds, {
    String? fontFamily,
  }) {
    final sheet = sheetScheme(scheme);
    final vibrant = ColorScheme.fromSeed(
      seedColor: scheme.primary,
      brightness: Brightness.dark,
      dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
    );
    return ScoreColors(
      fontFamily: fontFamily,
      paper: sheetPaper,
      ink: sheet.onSurfaceVariant,
      lines: sheet.outline,
      playhead: vibrant.primary,
      // Dark schemes' primary is a pastel tone; at full saturation it
      // stands out from the grey notes.
      sounding: HSLColor.fromColor(
        vibrant.primary,
      ).withSaturation(1).withLightness(0.66).toColor(),
      parts: {
        for (final (i, id) in partIds.indexed) id: partColor(scheme, i),
      },
    );
  }

  /// The page behind the music.
  final Color paper;
  final Color ink;
  final Color lines;

  /// The band and line marking where playback is.
  final Color playhead;

  /// Notes sounding now.
  final Color sounding;
  final Map<String, Color> parts;

  /// The app's font, for names and labels (music symbols have their own).
  final String? fontFamily;

  Color part(String id) => parts[id] ?? ink;

  @override
  bool operator ==(Object other) =>
      other is ScoreColors &&
      other.ink == ink &&
      other.lines == lines &&
      other.paper == paper &&
      other.playhead == playhead &&
      other.sounding == sounding &&
      other.fontFamily == fontFamily &&
      _sameParts(other.parts);

  bool _sameParts(Map<String, Color> other) =>
      other.length == parts.length &&
      parts.entries.every((e) => other[e.key] == e.value);

  @override
  int get hashCode => Object.hash(ink, lines, paper, parts.length);
}

/// The black desk the sheet lies on, and the sheet (black too, for the
/// most contrast; its border makes it a page).
const sheetDesk = Color(0xFF000000);
const sheetPaper = Color(0xFF000000);

/// The app's scheme, dark (the sheet is always on black).
ColorScheme sheetScheme(ColorScheme scheme) =>
    scheme.brightness == Brightness.dark
    ? scheme
    : ColorScheme.fromSeed(
        seedColor: scheme.primary,
        brightness: Brightness.dark,
      );

final _partColors = <(int, int), Color>{};

/// The [index]th part's color, readable on the black page: the primary
/// seed turned by the golden angle per part (distinct for any number of
/// parts), each the primary of its own dark Material scheme.
Color partColor(ColorScheme scheme, int index) {
  final seed = scheme.primary;
  return _partColors.putIfAbsent((seed.toARGB32(), index), () {
    final hsl = HSLColor.fromColor(seed);
    return ColorScheme.fromSeed(
      seedColor: hsl.withHue((hsl.hue + index * 137.508) % 360).toColor(),
      brightness: Brightness.dark,
    ).primary;
  });
}

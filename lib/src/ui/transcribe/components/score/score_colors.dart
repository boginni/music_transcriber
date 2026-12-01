import 'package:flutter/material.dart';

/// The sheet in the app's colors (not paper): ink and staff lines from the
/// color scheme, and one color per part for its label, matching the
/// mixer's strips.
class ScoreColors {
  const ScoreColors({
    required this.ink,
    required this.lines,
    required this.parts,
    this.fontFamily,
  });

  factory ScoreColors.of(
    ColorScheme scheme,
    List<String> partIds, {
    String? fontFamily,
  }) {
    return ScoreColors(
      fontFamily: fontFamily,
      ink: scheme.onSurface,
      lines: scheme.onSurfaceVariant.withValues(alpha: 0.7),
      parts: {
        for (final (i, id) in partIds.indexed) id: partColor(scheme, i),
      },
    );
  }

  final Color ink;
  final Color lines;
  final Map<String, Color> parts;

  /// The app's font, for names and labels (music symbols have their own).
  final String? fontFamily;

  Color part(String id) => parts[id] ?? ink;

  @override
  bool operator ==(Object other) =>
      other is ScoreColors &&
      other.ink == ink &&
      other.lines == lines &&
      other.fontFamily == fontFamily &&
      _sameParts(other.parts);

  bool _sameParts(Map<String, Color> other) =>
      other.length == parts.length &&
      parts.entries.every((e) => other[e.key] == e.value);

  @override
  int get hashCode => Object.hash(ink, lines, parts.length);
}

/// The [index]th part's color: the scheme's primary hue turned by the
/// golden angle per part (distinct for any number of parts), light enough
/// to read on the scheme's surface.
Color partColor(ColorScheme scheme, int index) {
  final primary = HSLColor.fromColor(scheme.primary);
  final dark = scheme.brightness == Brightness.dark;
  return HSLColor.fromAHSL(
    1,
    (primary.hue + index * 137.508) % 360,
    0.55,
    dark ? 0.72 : 0.42,
  ).toColor();
}

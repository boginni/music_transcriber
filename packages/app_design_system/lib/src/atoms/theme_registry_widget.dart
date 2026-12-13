import 'package:flutter/material.dart';

class ThemeRegistryWidget extends InheritedWidget {
  final ThemeData lightTheme;
  final ThemeData darkTheme;

  const ThemeRegistryWidget({
    super.key,
    required this.lightTheme,
    required this.darkTheme,
    required super.child,
  });

  static ThemeRegistryWidget of(BuildContext context) {
    final result = context
        .dependOnInheritedWidgetOfExactType<ThemeRegistryWidget>();

    assert(
      result != null,
      'No ThemeRegistryWidget found in context. Wrap your app in one.',
    );

    return result!;
  }

  @override
  bool updateShouldNotify(ThemeRegistryWidget oldWidget) {
    return lightTheme != oldWidget.lightTheme ||
        darkTheme != oldWidget.darkTheme;
  }
}

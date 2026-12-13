import 'package:flutter/material.dart';

import 'theme_registry_widget.dart';

class InverseBrightnessBuilder extends StatelessWidget {
  const InverseBrightnessBuilder({
    super.key,
    this.reverseBrightness = true,
    required this.builder,
  });

  final bool reverseBrightness;
  final Widget Function(BuildContext context, ThemeData theme) builder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentBrightness = theme.brightness;

    final registry = ThemeRegistryWidget.of(context);

    final isLight = currentBrightness == Brightness.light;

    final invertedTheme = reverseBrightness
        ? (isLight ? registry.darkTheme : registry.lightTheme)
        : theme;

    return Theme(
      data: invertedTheme,
      child: Builder(
        builder: (context) {
          return builder(
            context,
            invertedTheme,
          );
        },
      ),
    );
  }
}

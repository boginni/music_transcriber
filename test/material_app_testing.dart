import 'package:flutter/material.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:music_transcriber/src/ui/app/extensions/theme_data_extensions.dart';

class MaterialAppTesting extends StatefulWidget {
  const MaterialAppTesting({
    super.key,
    required this.builder,
  });

  final WidgetBuilder builder;

  @override
  State<MaterialAppTesting> createState() => _MaterialAppTestingState();
}

class _MaterialAppTestingState extends State<MaterialAppTesting> {
  ThemeData get lightTheme => ThemeData.light(
    useMaterial3: true,
  ).withAppTheme(shouldUseCustomFont: false);

  ThemeData get darkTheme => ThemeData.dark(
    useMaterial3: true,
  ).withAppTheme(shouldUseCustomFont: false);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: lightTheme,
      darkTheme: darkTheme,
      home: Scaffold(
        body: Builder(builder: widget.builder),
      ),
    );
  }
}

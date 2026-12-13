import 'package:flutter/material.dart';

import 'src/gen/app_localizations.g.dart';

export 'src/gen/app_localizations.g.dart' show AppLocalizations;

extension AppL10nExtension on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ??
      (throw Exception('AppLocalizations not found in context'));
}

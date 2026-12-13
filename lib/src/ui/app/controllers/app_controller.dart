import 'package:flutter/material.dart';

import '../../../domain/repositories/server_process_repository.dart';
import '../app_routes.dart';
import 'app_store.dart';

class AppController {
  final AppStore store;
  final ServerProcessRepository serverProcessRepository;
  final AppRoutes appRoutes;

  const AppController(
    this.store,
    this.serverProcessRepository, {
    required this.appRoutes,
  });

  Future<void> init() async {}

  /// The app is closing: nothing is left to show a failure.
  Future<void> close() async {
    final stopResult = await serverProcessRepository.stop();

    if (stopResult.isFailure) {
      debugPrint('The server was not stopped: ${stopResult.failure}');
    }
  }

  Future<void> setThemeMode(ThemeMode? themeMode) async {
    if (themeMode == null) {
      return;
    }

    store.themeMode = themeMode;
  }

  Future<void> setLocale(Locale? locale) async {
    if (locale == null) {
      return;
    }

    store.locale = locale;
  }
}

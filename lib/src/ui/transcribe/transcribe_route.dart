import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../app/app_dependencies.dart';
import 'controllers/library_controller.dart';
import 'controllers/library_store.dart';
import 'controllers/player_controller.dart';
import 'controllers/player_store.dart';
import 'controllers/server_status_controller.dart';
import 'controllers/server_status_store.dart';
import 'controllers/sheet_options_store.dart';
import 'controllers/transcribe_controller.dart';
import 'controllers/transcribe_options_store.dart';
import 'controllers/transcribe_store.dart';
import 'pages/transcribe_page.dart';

class TranscribeRouteConfig extends AppRouteConfig {
  static const basePath = 'transcribe';

  @override
  final fullPath = '/$basePath';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) {
    return true;
  }

  @override
  AppRoute getRouteFromParams(Map<String, String> params) {
    return TranscribeRoute();
  }
}

class TranscribeRoute extends AppRoute {
  TranscribeRoute();

  @override
  String toPath() => Uri(
    path: '/${TranscribeRouteConfig.basePath}',
  ).toString();

  late final controller = TranscribeController(
    AppDependencies.get(),
    AppDependencies.get(),
    store: TranscribeStore(),
    optionsStore: TranscribeOptionsStore(),
    sheetOptionsStore: SheetOptionsStore(),
    libraryController: LibraryController(
      AppDependencies.get(),
      store: LibraryStore(),
    ),
    playerController: PlayerController(
      AppDependencies.get(),
      store: PlayerStore(),
    ),
    statusController: ServerStatusController(
      AppDependencies.get(),
      store: ServerStatusStore(),
    ),
  );

  @override
  Widget toScreen({Object? extra}) {
    return TranscribePage(controller: controller);
  }
}

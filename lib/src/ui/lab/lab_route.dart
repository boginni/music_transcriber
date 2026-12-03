import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../app/app_dependencies.dart';
import '../transcribe/controllers/player_controller.dart';
import '../transcribe/controllers/player_store.dart';
import '../transcribe/controllers/server_status_controller.dart';
import '../transcribe/controllers/server_status_store.dart';
import 'controllers/lab_controller.dart';
import 'controllers/lab_store.dart';
import 'pages/lab_page.dart';

class LabRouteConfig extends AppRouteConfig {
  static const basePath = 'lab';

  @override
  final fullPath = '/$basePath';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) => true;

  @override
  AppRoute getRouteFromParams(Map<String, String> params) => LabRoute();
}

class LabRoute extends AppRoute {
  LabRoute();

  @override
  String toPath() => Uri(path: '/${LabRouteConfig.basePath}').toString();

  late final controller = LabController(
    AppDependencies.get(),
    AppDependencies.get(),
    store: LabStore(),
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
  Widget toScreen({Object? extra}) => LabPage(controller: controller);
}

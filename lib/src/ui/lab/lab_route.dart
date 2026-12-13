import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../app/app_dependencies.dart';
import '../player/controllers/player_controller.dart';
import '../player/controllers/player_store.dart';
import '../server_status/controllers/server_status_controller.dart';
import '../server_status/controllers/server_status_store.dart';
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
  AppRoute getRouteFromParams(Map<String, String> params) {
    final experimentId = params['experiment'];

    return LabRoute(
      experimentId: experimentId == null || experimentId.isEmpty
          ? null
          : experimentId,
    );
  }
}

class LabRoute extends AppRoute {
  LabRoute({this.experimentId});

  final String? experimentId;

  late final store = LabStore();
  late final playerStore = PlayerStore();
  late final statusStore = ServerStatusStore();

  @override
  String toPath() => Uri(
    path: '/${LabRouteConfig.basePath}',
    queryParameters: {'experiment': ?experimentId},
  ).toString();

  @override
  Widget toScreen({Object? extra}) {
    return LabPage(
      controller: LabController(
        AppDependencies.get(),
        AppDependencies.get(),
        AppDependencies.get(),
        store: store,
        playerController: PlayerController(
          AppDependencies.get(),
          store: playerStore,
        ),
        statusController: ServerStatusController(
          AppDependencies.get(),
          store: statusStore,
        ),
        experimentId: experimentId,
      ),
    );
  }
}

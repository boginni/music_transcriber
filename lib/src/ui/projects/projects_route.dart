import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../app/app_dependencies.dart';
import '../server_status/controllers/server_process_controller.dart';
import '../server_status/controllers/server_process_store.dart';
import '../server_status/controllers/server_status_controller.dart';
import '../server_status/controllers/server_status_store.dart';
import 'controllers/projects_controller.dart';
import 'controllers/projects_store.dart';
import 'pages/projects_page.dart';

class ProjectsRouteConfig extends AppRouteConfig {
  static const basePath = 'projects';

  @override
  final fullPath = '/$basePath';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) {
    return true;
  }

  @override
  AppRoute getRouteFromParams(Map<String, String> params) {
    return ProjectsRoute();
  }
}

class ProjectsRoute extends AppRoute {
  ProjectsRoute();

  late final store = ProjectsStore();
  late final statusStore = ServerStatusStore();
  late final processStore = ServerProcessStore();

  @override
  String toPath() => Uri(
    path: '/${ProjectsRouteConfig.basePath}',
  ).toString();

  @override
  Widget toScreen({Object? extra}) {
    return ProjectsPage(
      controller: ProjectsController(
        AppDependencies.get(),
        AppDependencies.get(),
        store: store,
        statusController: ServerStatusController(
          AppDependencies.get(),
          store: statusStore,
        ),
        processController: ServerProcessController(
          AppDependencies.get(),
          store: processStore,
        ),
      ),
    );
  }
}

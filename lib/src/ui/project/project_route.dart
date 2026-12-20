import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../domain/dto/entities/transcription/recording_entity.dart';
import '../app/app_dependencies.dart';
import '../player/controllers/player_controller.dart';
import '../player/controllers/player_store.dart';
import '../server_status/controllers/server_status_controller.dart';
import '../server_status/controllers/server_status_store.dart';
import 'controllers/project_controller.dart';
import 'controllers/project_store.dart';
import 'pages/project_page.dart';

class ProjectRouteConfig extends AppRouteConfig {
  static const basePath = 'projects';

  @override
  final fullPath = '/$basePath/:projectId';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) {
    return params['projectId']?.isNotEmpty ?? false;
  }

  @override
  AppRoute getRouteFromParams(Map<String, String> params) {
    final start = int.tryParse(params['start'] ?? '');
    final end = int.tryParse(params['end'] ?? '');
    final isValidRange = start != null && end != null && end > start;

    return ProjectRoute(
      projectId: params['projectId'],
      selection: isValidRange
          ? ClipEntity(
              start: Duration(milliseconds: start),
              end: Duration(milliseconds: end),
            )
          : null,
    );
  }
}

class ProjectRoute extends AppRoute {
  ProjectRoute({required this.projectId, this.selection});

  final String? projectId;
  final ClipEntity? selection;

  late final store = ProjectStore();
  late final playerStore = PlayerStore();
  late final statusStore = ServerStatusStore();

  @override
  String toPath() => Uri(
    path: '/${ProjectRouteConfig.basePath}/$projectId',
    queryParameters: switch (selection) {
      final clip? => {
        'start': '${clip.start.inMilliseconds}',
        'end': '${clip.end.inMilliseconds}',
      },
      null => null,
    },
  ).toString();

  @override
  Widget toScreen({Object? extra}) {
    return ProjectPage(
      controller: ProjectController(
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
        projectId: projectId,
        initialSelection: selection,
      ),
    );
  }
}

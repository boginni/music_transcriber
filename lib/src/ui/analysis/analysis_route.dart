import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../domain/dto/entities/transcription/recording_entity.dart';
import '../app/app_dependencies.dart';
import '../server_status/controllers/server_status_controller.dart';
import '../server_status/controllers/server_status_store.dart';
import 'controllers/analysis_controller.dart';
import 'controllers/analysis_store.dart';
import 'pages/analysis_page.dart';

class AnalysisRouteConfig extends AppRouteConfig {
  static const basePath = 'analyze';

  @override
  final fullPath = '/projects/:projectId/$basePath';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) {
    return (params['projectId']?.isNotEmpty ?? false) &&
        int.tryParse(params['start'] ?? '') != null &&
        int.tryParse(params['end'] ?? '') != null;
  }

  @override
  AppRoute getRouteFromParams(Map<String, String> params) {
    final start = int.tryParse(params['start'] ?? '');
    final end = int.tryParse(params['end'] ?? '');
    final isValidRange = start != null && end != null && end > start;

    return AnalysisRoute(
      projectId: params['projectId'],
      range: isValidRange
          ? ClipEntity(
              start: Duration(milliseconds: start),
              end: Duration(milliseconds: end),
            )
          : null,
    );
  }
}

class AnalysisRoute extends AppRoute {
  AnalysisRoute({required this.projectId, required this.range});

  final String? projectId;
  final ClipEntity? range;

  late final store = AnalysisStore();
  late final statusStore = ServerStatusStore();

  @override
  String toPath() => Uri(
    path: '/projects/$projectId/${AnalysisRouteConfig.basePath}',
    queryParameters: {
      'start': '${range?.start.inMilliseconds}',
      'end': '${range?.end.inMilliseconds}',
    },
  ).toString();

  @override
  Widget toScreen({Object? extra}) {
    return AnalysisPage(
      controller: AnalysisController(
        AppDependencies.get(),
        AppDependencies.get(),
        store: store,
        statusController: ServerStatusController(
          AppDependencies.get(),
          store: statusStore,
        ),
        projectId: projectId,
        range: range,
      ),
    );
  }
}

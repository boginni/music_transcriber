import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../domain/dto/entities/transcription/recording_entity.dart';
import '../app/app_dependencies.dart';
import '../player/controllers/player_controller.dart';
import '../player/controllers/player_store.dart';
import 'controllers/instruments_controller.dart';
import 'controllers/instruments_store.dart';
import 'pages/instruments_page.dart';

class InstrumentsRouteConfig extends AppRouteConfig {
  static const basePath = 'instruments';

  @override
  final fullPath = '/projects/:projectId/$basePath';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) {
    return params['projectId']?.isNotEmpty ?? false;
  }

  @override
  AppRoute getRouteFromParams(Map<String, String> params) {
    final start = int.tryParse(params['start'] ?? '');
    final end = int.tryParse(params['end'] ?? '');
    final isValidRange = start != null && end != null && end > start;
    final analysisId = params['analysis'];

    return InstrumentsRoute(
      projectId: params['projectId'],
      range: isValidRange
          ? ClipEntity(
              start: Duration(milliseconds: start),
              end: Duration(milliseconds: end),
            )
          : null,
      analysisId: analysisId == null || analysisId.isEmpty ? null : analysisId,
    );
  }
}

class InstrumentsRoute extends AppRoute {
  InstrumentsRoute({
    required this.projectId,
    required this.range,
    this.analysisId,
  });

  final String? projectId;
  final ClipEntity? range;
  final String? analysisId;

  late final store = InstrumentsStore();
  late final playerStore = PlayerStore();

  @override
  String toPath() => Uri(
    path: '/projects/$projectId/${InstrumentsRouteConfig.basePath}',
    queryParameters: {
      'start': ?range?.start.inMilliseconds.toString(),
      'end': ?range?.end.inMilliseconds.toString(),
      'analysis': ?analysisId,
    },
  ).toString();

  @override
  Widget toScreen({Object? extra}) {
    return InstrumentsPage(
      controller: InstrumentsController(
        AppDependencies.get(),
        store: store,
        playerController: PlayerController(
          AppDependencies.get(),
          store: playerStore,
        ),
        projectId: projectId,
        range: range,
        analysisId: analysisId,
      ),
    );
  }
}

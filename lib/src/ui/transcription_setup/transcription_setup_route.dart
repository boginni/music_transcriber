import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../domain/dto/entities/transcription/recording_entity.dart';
import '../../domain/dto/entities/transcription/separation_mode.dart';
import '../app/app_dependencies.dart';
import '../server_status/controllers/server_status_controller.dart';
import '../server_status/controllers/server_status_store.dart';
import 'controllers/transcription_setup_controller.dart';
import 'controllers/transcription_setup_store.dart';
import 'pages/transcription_setup_page.dart';

class TranscriptionSetupRouteConfig extends AppRouteConfig {
  static const basePath = 'transcribe';

  @override
  final fullPath = '/projects/:projectId/$basePath';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) {
    return (params['projectId']?.isNotEmpty ?? false) &&
        SeparationMode.values.asNameMap().containsKey(params['separation']);
  }

  @override
  AppRoute getRouteFromParams(Map<String, String> params) {
    final start = int.tryParse(params['start'] ?? '');
    final end = int.tryParse(params['end'] ?? '');
    final analysisId = params['analysis'];
    return TranscriptionSetupRoute(
      projectId: params['projectId'],
      range: start == null || end == null || end <= start
          ? null
          : ClipEntity(
              start: Duration(milliseconds: start),
              end: Duration(milliseconds: end),
            ),
      separation: SeparationMode.values.asNameMap()[params['separation']],
      instrumentIds: [
        for (final id in (params['instruments'] ?? '').split(','))
          if (id.trim().isNotEmpty) id.trim(),
      ],
      analysisId: analysisId == null || analysisId.isEmpty ? null : analysisId,
    );
  }
}

class TranscriptionSetupRoute extends AppRoute {
  TranscriptionSetupRoute({
    required this.projectId,
    required this.range,
    required this.separation,
    this.instrumentIds = const [],
    this.analysisId,
  });

  final String? projectId;
  final ClipEntity? range;
  final SeparationMode? separation;
  final List<String> instrumentIds;
  final String? analysisId;

  late final store = TranscriptionSetupStore();
  late final statusStore = ServerStatusStore();

  @override
  String toPath() => Uri(
    path: '/projects/$projectId/${TranscriptionSetupRouteConfig.basePath}',
    queryParameters: {
      if (range case final range?) ...{
        'start': '${range.start.inMilliseconds}',
        'end': '${range.end.inMilliseconds}',
      },
      'separation': ?separation?.name,
      if (instrumentIds.isNotEmpty) 'instruments': instrumentIds.join(','),
      'analysis': ?analysisId,
    },
  ).toString();

  @override
  Widget toScreen({Object? extra}) {
    return TranscriptionSetupPage(
      controller: TranscriptionSetupController(
        AppDependencies.get(),
        AppDependencies.get(),
        store: store,
        statusController: ServerStatusController(
          AppDependencies.get(),
          store: statusStore,
        ),
        projectId: projectId,
        range: range,
        separation: separation,
        instrumentIds: instrumentIds,
        analysisId: analysisId,
      ),
    );
  }
}

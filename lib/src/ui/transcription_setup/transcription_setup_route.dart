import 'dart:convert';

import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../domain/dto/entities/transcription/recording_entity.dart';
import '../../domain/dto/entities/transcription/separation_mode_enum.dart';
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
        SeparationModeEnum.values.asNameMap().containsKey(params['separation']);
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
      separation: SeparationModeEnum.values.asNameMap()[params['separation']],
      instrumentIds: [
        for (final id in (params['instruments'] ?? '').split(','))
          if (id.trim().isNotEmpty) id.trim(),
      ],
      ownParts: _ownParts(params['parts']),
      analysisId: analysisId == null || analysisId.isEmpty ? null : analysisId,
    );
  }

  // `[{"id", "name", "prompt", "label"}]`; whatever doesn't parse is left out.
  static List<PartRequestEntity> _ownParts(String? text) {
    if (text == null || text.isEmpty) {
      return const [];
    }
    final Object? parsed;
    try {
      parsed = jsonDecode(text);
    } on FormatException {
      return const [];
    }
    return [
      if (parsed is List)
        for (final p in parsed)
          if (p case {
            'id': final String id,
            'name': final String name,
            'prompt': final String prompt,
          })
            PartRequestEntity(
              id: id,
              name: name,
              prompt: prompt,
              label: p['label'] is String ? p['label'] as String : null,
            ),
    ];
  }
}

class TranscriptionSetupRoute extends AppRoute {
  TranscriptionSetupRoute({
    required this.projectId,
    required this.range,
    required this.separation,
    this.instrumentIds = const [],
    this.ownParts = const [],
    this.analysisId,
  });

  final String? projectId;
  final ClipEntity? range;
  final SeparationModeEnum? separation;
  final List<String> instrumentIds;
  final List<PartRequestEntity> ownParts;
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
      if (ownParts.isNotEmpty)
        'parts': jsonEncode([
          for (final p in ownParts)
            {'id': p.id, 'name': p.name, 'prompt': p.prompt, 'label': p.label},
        ]),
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
        ownParts: ownParts,
        analysisId: analysisId,
      ),
    );
  }
}

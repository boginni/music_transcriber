import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';
import 'package:sheet_music/sheet_music.dart';

import '../app/app_dependencies.dart';
import '../player/controllers/player_controller.dart';
import '../player/controllers/player_store.dart';
import '../server_status/controllers/server_status_controller.dart';
import '../server_status/controllers/server_status_store.dart';
import 'controllers/sheet_controller.dart';
import 'controllers/sheet_store.dart';
import 'controllers/sheet_view_store.dart';
import 'pages/sheet_page.dart';

class SheetRouteConfig extends AppRouteConfig {
  static const basePath = 'sheets';

  @override
  final fullPath = '/$basePath/:jobId';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) {
    return params['jobId']?.isNotEmpty ?? false;
  }

  @override
  AppRoute getRouteFromParams(Map<String, String> params) {
    return SheetRoute(jobId: params['jobId']);
  }
}

class SheetRoute extends AppRoute {
  SheetRoute({required this.jobId});

  final String? jobId;

  late final store = SheetStore();
  late final viewStore = SheetViewStore();
  late final playerStore = PlayerStore();
  late final statusStore = ServerStatusStore();
  late final scoreStore = ScoreViewStore();
  late final scorePlaybackStore = ScorePlaybackStore();

  @override
  String toPath() => Uri(
    path: '/${SheetRouteConfig.basePath}/$jobId',
  ).toString();

  @override
  Widget toScreen({Object? extra}) {
    return SheetPage(
      controller: SheetController(
        AppDependencies.get(),
        AppDependencies.get(),
        store: store,
        viewStore: viewStore,
        playerController: PlayerController(
          AppDependencies.get(),
          store: playerStore,
        ),
        statusController: ServerStatusController(
          AppDependencies.get(),
          store: statusStore,
        ),
        scoreController: ScoreViewController(
          store: scoreStore,
          playback: scorePlaybackStore,
        ),
        jobId: jobId,
      ),
    );
  }
}

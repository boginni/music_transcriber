import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../analysis/analysis_route.dart';
import '../history/history_route.dart';
import '../instruments/instruments_route.dart';
import '../lab/lab_route.dart';
import '../project/project_route.dart';
import '../projects/projects_route.dart';
import '../sheet/sheet_route.dart';
import '../shell/shell_routes.dart';
import '../splash/splash_route.dart';
import '../transcription_setup/transcription_setup_route.dart';

class AppRoutes {
  AppRoutes();

  GoRouter? _router;

  final navigatorKey = GlobalKey<NavigatorState>();

  GoRouter get routes {
    return _router ??= GoRouter(
      initialLocation: ProjectsRoute().toPath(),
      navigatorKey: navigatorKey,
      routes: [
        CustomGoRoute(
          config: SplashRouteConfig(),
        ),
        CustomGoRoute(
          config: ShellRouteConfig(),
        ),
        CustomGoRoute(
          config: HistoryRouteConfig(),
        ),
        CustomGoRoute(
          config: ProjectsRouteConfig(),
        ),
        CustomGoRoute(
          config: ProjectRouteConfig(),
        ),
        CustomGoRoute(
          config: AnalysisRouteConfig(),
        ),
        CustomGoRoute(
          config: InstrumentsRouteConfig(),
        ),
        CustomGoRoute(
          config: TranscriptionSetupRouteConfig(),
        ),
        CustomGoRoute(
          config: SheetRouteConfig(),
        ),
        CustomGoRoute(
          config: LabRouteConfig(),
        ),
      ],
    );
  }
}

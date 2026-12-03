import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../history/history_route.dart';
import '../lab/lab_route.dart';
import '../shell/shell_routes.dart';
import '../splash/splash_route.dart';
import '../transcribe/transcribe_route.dart';

class AppRoutes {
  AppRoutes();

  GoRouter? _router;

  final navigatorKey = GlobalKey<NavigatorState>();

  GoRouter get routes {
    return _router ??= GoRouter(
      // POC: start straight on the transcriber page.
      initialLocation: TranscribeRoute().toPath(),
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
          config: TranscribeRouteConfig(),
        ),
        CustomGoRoute(
          config: LabRouteConfig(),
        ),
      ],
    );
  }
}

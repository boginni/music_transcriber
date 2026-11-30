import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import 'transcribe_page.dart';

class TranscribeRouteConfig extends AppRouteConfig {
  static const basePath = 'transcribe';

  @override
  final fullPath = '/$basePath';

  @override
  bool hasValidParams(Map<String, String> params, {Object? extra}) => true;

  @override
  AppRoute getRouteFromParams(Map<String, String> params) => TranscribeRoute();
}

class TranscribeRoute extends AppRoute {
  TranscribeRoute();

  @override
  String toPath() => '/${TranscribeRouteConfig.basePath}';

  @override
  Widget toScreen({Object? extra}) => const TranscribePage();
}

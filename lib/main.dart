import 'package:flutter/material.dart';

import 'src/ui/app/app_dependencies.dart';
import 'src/ui/app/app_widget.dart';
import 'src/ui/app/controllers/app_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  AppDependencies.init();

  final controller = AppController(
    AppDependencies.get(),
    AppDependencies.get(),
    appRoutes: AppDependencies.get(),
  );

  AppDependencies.registerSingleton(controller);

  runApp(AppWidget(controller: controller));
}

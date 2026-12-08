import 'package:flutter/material.dart';

import '../home/pages/home_page.dart';
import 'controller/shell_controller.dart';

class ShellPage extends StatelessWidget {
  const ShellPage({
    required this.controller,
    super.key,
  });

  final ShellController controller;

  @override
  Widget build(BuildContext context) {
    return HomePage(
      controller: controller.homeController,
    );
  }
}

import 'package:flutter/material.dart';

class ProjectsLoadingComponent extends StatelessWidget {
  const ProjectsLoadingComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

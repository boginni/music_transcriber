import 'package:flutter/material.dart';

class ProjectLoadingComponent extends StatelessWidget {
  const ProjectLoadingComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

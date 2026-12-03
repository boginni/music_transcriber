import 'package:flutter/material.dart';

class AnalysisLoadingComponent extends StatelessWidget {
  const AnalysisLoadingComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

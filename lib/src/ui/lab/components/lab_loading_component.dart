import 'package:flutter/material.dart';

class LabLoadingComponent extends StatelessWidget {
  const LabLoadingComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

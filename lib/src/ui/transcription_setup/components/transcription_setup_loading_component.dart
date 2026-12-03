import 'package:flutter/material.dart';

class TranscriptionSetupLoadingComponent extends StatelessWidget {
  const TranscriptionSetupLoadingComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

import 'package:flutter/material.dart';

class InstrumentsLoadingComponent extends StatelessWidget {
  const InstrumentsLoadingComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

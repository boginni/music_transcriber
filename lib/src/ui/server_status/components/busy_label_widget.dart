import 'package:flutter/material.dart';

class BusyLabelWidget extends StatelessWidget {
  const BusyLabelWidget({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        const SizedBox.square(
          dimension: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        Text(label),
      ],
    );
  }
}

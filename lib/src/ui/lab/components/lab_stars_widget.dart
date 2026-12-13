import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';

class LabStarsWidget extends StatelessWidget {
  const LabStarsWidget({super.key, required this.cut, required this.onRate});

  final LabCutEntity cut;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: .min,
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            key: ValueKey('star-${cut.id}-$i'),
            visualDensity: VisualDensity.compact,
            onPressed: () => onRate(i),
            icon: Icon(
              i <= cut.rating ? Icons.star_rounded : Icons.star_outline_rounded,
              color: i <= cut.rating ? Colors.amber : null,
            ),
          ),
      ],
    );
  }
}

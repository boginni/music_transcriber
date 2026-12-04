import 'package:flutter/material.dart';

import '../entities/score_colors.dart';

class ScoreAllHiddenComponent extends StatelessWidget {
  const ScoreAllHiddenComponent({
    super.key,
    required this.text,
    required this.colors,
  });

  final String text;
  final ScoreColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: colors.ink),
      ),
    );
  }
}

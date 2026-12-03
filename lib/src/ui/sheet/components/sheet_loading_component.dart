import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

class SheetLoadingComponent extends StatelessWidget {
  const SheetLoadingComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          const CircularProgressIndicator(),
          Text(context.l10n.loading_the_sheet),
        ],
      ),
    );
  }
}

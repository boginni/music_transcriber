import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../controllers/sheet_width_enum.dart';

class SheetWidthField extends StatelessWidget {
  const SheetWidthField({
    super.key,
    required this.width,
    required this.onWidth,
  });

  final SheetWidthEnum width;
  final ValueChanged<SheetWidthEnum> onWidth;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return SegmentedButton<SheetWidthEnum>(
      key: const ValueKey('sheet-width'),
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        ButtonSegment(
          value: SheetWidthEnum.normal,
          icon: const Icon(Icons.crop_portrait),
          tooltip: l10n.normal_width,
        ),
        ButtonSegment(
          value: SheetWidthEnum.wide,
          icon: const Icon(Icons.crop_landscape),
          tooltip: l10n.wide,
        ),
        ButtonSegment(
          value: SheetWidthEnum.full,
          icon: const Icon(Icons.fit_screen_outlined),
          tooltip: l10n.full_width,
        ),
      ],
      selected: {width},
      onSelectionChanged: (s) => onWidth(s.first),
    );
  }
}

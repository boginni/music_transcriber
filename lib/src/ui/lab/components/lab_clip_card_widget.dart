import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../app/extensions/context_extensions.dart';
import 'lab_derive_enum.dart';
import 'lab_derive_menu_widget.dart';

class LabClipCardWidget extends StatelessWidget {
  const LabClipCardWidget({
    super.key,
    required this.heard,
    required this.enabled,
    required this.onHear,
    required this.onDerive,
  });

  final bool heard;
  final bool enabled;
  final VoidCallback onHear;
  final ValueChanged<LabDeriveEnum> onDerive;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: heard ? scheme.primaryContainer.withValues(alpha: 0.35) : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: heard ? scheme.primary : scheme.outlineVariant,
          width: heard ? 2 : 1,
        ),
      ),
      padding: const .all(8),
      child: Row(
        spacing: 8,
        children: [
          IconButton.filledTonal(
            key: const ValueKey('hear-clip'),
            isSelected: heard,
            tooltip: context.l10n.hear_this_one,
            onPressed: onHear,
            icon: const Icon(Icons.headphones_outlined),
            selectedIcon: const Icon(Icons.headphones),
          ),
          Expanded(
            child: Text(
              context.l10n.original_clip,
              style: context.textTheme.titleMedium,
            ),
          ),
          LabDeriveMenuWidget(
            key: const ValueKey('derive-clip'),
            enabled: enabled,
            onDerive: onDerive,
          ),
        ],
      ),
    );
  }
}

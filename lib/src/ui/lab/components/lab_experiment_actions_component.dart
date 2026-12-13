import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'lab_derive_enum.dart';

class LabExperimentActionsComponent extends StatelessWidget {
  const LabExperimentActionsComponent({
    super.key,
    required this.pending,
    required this.onRun,
    required this.onDerive,
  });

  final int pending;
  final VoidCallback onRun;
  final ValueChanged<LabDeriveEnum> onDerive;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          key: const ValueKey('lab-run'),
          onPressed: pending == 0 ? null : onRun,
          icon: const Icon(Icons.play_arrow),
          label: Text(l10n.extract_x_pending(pending)),
        ),
        OutlinedButton.icon(
          key: const ValueKey('lab-add'),
          onPressed: () => onDerive(LabDeriveEnum.sam),
          icon: const Icon(Icons.add),
          label: Text(l10n.add_descriptions),
        ),
        OutlinedButton.icon(
          key: const ValueKey('lab-remove-drums'),
          onPressed: () => onDerive(LabDeriveEnum.removeDrums),
          icon: const Icon(Icons.filter_alt_outlined),
          label: Text(l10n.remove_drums),
        ),
      ],
    );
  }
}

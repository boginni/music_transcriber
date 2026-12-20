import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import 'lab_preset_enum.dart';

String labPresetName(BuildContext context, LabPresetEnum preset) =>
    switch (preset) {
      LabPresetEnum.guitar => context.l10n.guitar_wordings,
      LabPresetEnum.roles => context.l10n.melody_and_rhythm,
      LabPresetEnum.violin => context.l10n.violin,
      LabPresetEnum.bass => context.l10n.bass,
    };

class LabDescriptionsFieldWidget extends StatelessWidget {
  const LabDescriptionsFieldWidget({super.key, required this.controller});

  final TextEditingController controller;

  void _addPreset(LabPresetEnum preset) {
    final have = controller.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final missingDescriptions = preset.descriptions.where(
      (description) => have.contains(description) == false,
    );

    controller.text = [...have, ...missingDescriptions].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: .center,
          children: [
            Text(l10n.add),

            for (final preset in LabPresetEnum.values)
              ActionChip(
                key: ValueKey('preset-${preset.name}'),
                avatar: const Icon(Icons.add, size: 16),
                label: Text(labPresetName(context, preset)),
                onPressed: () => _addPreset(preset),
              ),
          ],
        ),
        TextField(
          key: const ValueKey('lab-descriptions'),
          controller: controller,
          minLines: 6,
          maxLines: 12,
          decoration: InputDecoration(
            labelText: l10n.descriptions_for_sam_one_per_line,
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }
}

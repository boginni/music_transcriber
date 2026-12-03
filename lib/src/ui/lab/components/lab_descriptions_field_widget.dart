import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import 'lab_presets.dart';

String labPresetName(BuildContext context, LabPreset preset) =>
    switch (preset) {
      LabPreset.guitar => context.l10n.lab_preset_guitar,
      LabPreset.roles => context.l10n.lab_preset_roles,
      LabPreset.violin => context.l10n.lab_preset_violin,
      LabPreset.bass => context.l10n.lab_preset_bass,
    };

class LabDescriptionsFieldWidget extends StatelessWidget {
  const LabDescriptionsFieldWidget({super.key, required this.controller});

  final TextEditingController controller;

  void _add(LabPreset preset) {
    final have = controller.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    controller.text = [
      ...have,
      for (final d in preset.descriptions)
        if (!have.contains(d)) d,
    ].join('\n');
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
            Text(l10n.lab_presets),
            for (final p in LabPreset.values)
              ActionChip(
                key: ValueKey('preset-${p.name}'),
                avatar: const Icon(Icons.add, size: 16),
                label: Text(labPresetName(context, p)),
                onPressed: () => _add(p),
              ),
          ],
        ),
        TextField(
          key: const ValueKey('lab-descriptions'),
          controller: controller,
          minLines: 6,
          maxLines: 12,
          decoration: InputDecoration(
            labelText: l10n.lab_descriptions,
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }
}

List<String> labLines(String text) => [
  for (final l in text.split('\n'))
    if (l.trim().isNotEmpty) l.trim(),
];

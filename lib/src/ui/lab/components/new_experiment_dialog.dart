import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../transcribe/components/model_pickers_component.dart';
import 'lab_presets.dart';

String labPresetName(BuildContext context, LabPreset preset) =>
    switch (preset) {
      LabPreset.guitar => context.l10n.lab_preset_guitar,
      LabPreset.roles => context.l10n.lab_preset_roles,
      LabPreset.violin => context.l10n.lab_preset_violin,
      LabPreset.bass => context.l10n.lab_preset_bass,
    };

/// Descriptions, one per line, with presets that add theirs (not twice).
class LabDescriptionsField extends StatelessWidget {
  const LabDescriptionsField({super.key, required this.controller});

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

/// A new experiment: which project, which part (start + length), SAM size,
/// descriptions.
class NewExperimentDialog extends StatefulWidget {
  const NewExperimentDialog({super.key, required this.projects});

  final List<ProjectSummaryEntity> projects;

  @override
  State<NewExperimentDialog> createState() => _NewExperimentDialogState();
}

class _NewExperimentDialogState extends State<NewExperimentDialog> {
  late ProjectSummaryEntity? _project = widget.projects.firstOrNull;
  final _start = TextEditingController(text: '0');
  final _length = TextEditingController(text: '60');
  final _name = TextEditingController();
  final _descriptions = TextEditingController();
  ModelSize _isolator = ModelSize.large;

  @override
  void dispose() {
    _start.dispose();
    _length.dispose();
    _name.dispose();
    _descriptions.dispose();
    super.dispose();
  }

  CreateLabExperimentParamsEntity? get _params {
    final project = _project;
    final start = double.tryParse(_start.text.replaceAll(',', '.'));
    final length = double.tryParse(_length.text.replaceAll(',', '.'));
    final lines = labLines(_descriptions.text);
    if (project == null ||
        start == null ||
        length == null ||
        start < 0 ||
        length < 1 ||
        lines.isEmpty) {
      return null;
    }
    Duration s(double v) => Duration(microseconds: (v * 1e6).round());
    final end = s(start + length);
    return CreateLabExperimentParamsEntity(
      projectId: project.id,
      start: s(start),
      end: end > project.duration ? project.duration : end,
      name: _name.text.trim(),
      isolator: _isolator,
      descriptions: lines,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final number = [
      FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
    ];
    return AlertDialog(
      title: Text(l10n.lab_new),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: ListenableBuilder(
            listenable: Listenable.merge([_start, _length, _descriptions]),
            builder: (context, child) => Column(
              crossAxisAlignment: .stretch,
              spacing: 12,
              children: [
                DropdownButtonFormField<ProjectSummaryEntity>(
                  key: const ValueKey('lab-project'),
                  initialValue: _project,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.lab_project),
                  items: [
                    for (final p in widget.projects)
                      DropdownMenuItem(value: p, child: Text(p.title)),
                  ],
                  onChanged: (p) => setState(() => _project = p),
                ),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('lab-start'),
                        controller: _start,
                        inputFormatters: number,
                        decoration: InputDecoration(labelText: l10n.lab_start),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('lab-length'),
                        controller: _length,
                        inputFormatters: number,
                        decoration: InputDecoration(
                          labelText: l10n.lab_length,
                        ),
                      ),
                    ),
                  ],
                ),
                SegmentedButton<ModelSize>(
                  showSelectedIcon: false,
                  segments: [
                    for (final s in ModelSize.values)
                      ButtonSegment(
                        value: s,
                        label: Text(isolatorLabel(context, s)),
                      ),
                  ],
                  selected: {_isolator},
                  onSelectionChanged: (s) =>
                      setState(() => _isolator = s.first),
                ),
                TextField(
                  key: const ValueKey('lab-name'),
                  controller: _name,
                  decoration: InputDecoration(labelText: l10n.lab_name),
                ),
                LabDescriptionsField(controller: _descriptions),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([_start, _length, _descriptions]),
          builder: (context, child) => FilledButton(
            key: const ValueKey('lab-create'),
            onPressed: _params == null
                ? null
                : () => Navigator.of(context).pop(_params),
            child: Text(l10n.lab_create),
          ),
        ),
      ],
    );
  }
}

/// More descriptions for an open experiment.
class AddDescriptionsDialog extends StatefulWidget {
  const AddDescriptionsDialog({super.key, this.source});

  /// What SAM cuts them from (null: the clip).
  final String? source;

  @override
  State<AddDescriptionsDialog> createState() => _AddDescriptionsDialogState();
}

class _AddDescriptionsDialogState extends State<AddDescriptionsDialog> {
  final _descriptions = TextEditingController();

  @override
  void dispose() {
    _descriptions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.lab_add),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 12,
          children: [
            Text(l10n.lab_from(widget.source ?? l10n.lab_original)),
            LabDescriptionsField(controller: _descriptions),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ListenableBuilder(
          listenable: _descriptions,
          builder: (context, child) => FilledButton(
            key: const ValueKey('lab-add-confirm'),
            onPressed: labLines(_descriptions.text).isEmpty
                ? null
                : () => Navigator.of(context).pop(labLines(_descriptions.text)),
            child: Text(l10n.lab_add),
          ),
        ),
      ],
    );
  }
}

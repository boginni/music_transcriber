import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/model_size_extensions.dart';
import 'lab_descriptions_field_widget.dart';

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
      title: Text(l10n.new_experiment),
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
                  decoration: InputDecoration(labelText: l10n.project),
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
                        decoration: InputDecoration(
                          labelText: l10n.start_seconds,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('lab-length'),
                        controller: _length,
                        inputFormatters: number,
                        decoration: InputDecoration(
                          labelText: l10n.length_seconds,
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
                        label: Text(s.isolatorName(context)),
                      ),
                  ],
                  selected: {_isolator},
                  onSelectionChanged: (s) =>
                      setState(() => _isolator = s.first),
                ),
                TextField(
                  key: const ValueKey('lab-name'),
                  controller: _name,
                  decoration: InputDecoration(labelText: l10n.name_optional),
                ),
                LabDescriptionsFieldWidget(controller: _descriptions),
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
            child: Text(l10n.create),
          ),
        ),
      ],
    );
  }
}

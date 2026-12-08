import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/model_size_extensions.dart';
import '../controllers/new_experiment_store.dart';
import 'lab_descriptions_field_widget.dart';

class NewExperimentDialog extends StatelessWidget {
  const NewExperimentDialog({super.key, required this.store});

  final NewExperimentStore store;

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
            listenable: store,
            builder: (context, child) => Column(
              crossAxisAlignment: .stretch,
              spacing: 12,
              children: [
                DropdownButtonFormField<ProjectSummaryEntity>(
                  key: const ValueKey('lab-project'),
                  initialValue: store.project,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.project),
                  items: [
                    for (final p in store.projects)
                      DropdownMenuItem(value: p, child: Text(p.title)),
                  ],
                  onChanged: (p) => store.project = p,
                ),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('lab-start'),
                        controller: store.start,
                        inputFormatters: number,
                        decoration: InputDecoration(
                          labelText: l10n.start_seconds,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('lab-length'),
                        controller: store.length,
                        inputFormatters: number,
                        decoration: InputDecoration(
                          labelText: l10n.length_seconds,
                        ),
                      ),
                    ),
                  ],
                ),
                SegmentedButton<ModelSizeEnum>(
                  showSelectedIcon: false,
                  segments: [
                    for (final s in ModelSizeEnum.values)
                      ButtonSegment(
                        value: s,
                        label: Text(s.isolatorName(context)),
                      ),
                  ],
                  selected: {store.isolator},
                  onSelectionChanged: (s) => store.isolator = s.first,
                ),
                TextField(
                  key: const ValueKey('lab-name'),
                  controller: store.name,
                  decoration: InputDecoration(labelText: l10n.name_optional),
                ),
                LabDescriptionsFieldWidget(controller: store.descriptions),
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
          listenable: Listenable.merge([
            store,
            store.start,
            store.length,
            store.descriptions,
          ]),
          builder: (context, child) => FilledButton(
            key: const ValueKey('lab-create'),
            onPressed: store.params == null
                ? null
                : () => Navigator.of(context).pop(store.params),
            child: Text(l10n.create),
          ),
        ),
      ],
    );
  }
}

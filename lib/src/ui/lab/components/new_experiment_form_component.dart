import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/model_size_extensions.dart';
import '../controllers/new_experiment_store.dart';
import 'lab_descriptions_field_widget.dart';

class NewExperimentFormComponent extends StatelessWidget {
  const NewExperimentFormComponent({
    super.key,
    required this.store,
  });

  final NewExperimentStore store;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numberFormatters = [
      FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
    ];

    return Column(
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        DropdownButtonFormField<ProjectSummaryEntity>(
          key: const ValueKey('lab-project'),
          initialValue: store.project,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.project),
          items: [
            for (final project in store.projects)
              DropdownMenuItem(
                value: project,
                child: Text(project.title),
              ),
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
                inputFormatters: numberFormatters,
                decoration: InputDecoration(
                  labelText: l10n.start_seconds,
                ),
              ),
            ),
            Expanded(
              child: TextField(
                key: const ValueKey('lab-length'),
                controller: store.length,
                inputFormatters: numberFormatters,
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
            for (final size in ModelSizeEnum.values)
              ButtonSegment(
                value: size,
                label: Text(size.isolatorName(context)),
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
    );
  }
}

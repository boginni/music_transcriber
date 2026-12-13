import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/model_size_extensions.dart';

class LabExperimentsComponent extends StatelessWidget {
  const LabExperimentsComponent({
    super.key,
    required this.experiments,
    required this.openId,
    required this.enabled,
    required this.onOpen,
  });

  final List<LabExperimentSummaryEntity> experiments;
  final String? openId;
  final bool enabled;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    if (experiments.isEmpty) {
      return Padding(
        padding: const .all(16),
        child: Text(l10n.no_experiments_yet),
      );
    }

    return ListView(
      children: [
        for (final experiment in experiments)
          ListTile(
            key: ValueKey('experiment-${experiment.id}'),
            selected: openId == experiment.id,
            title: Text(experiment.name),
            subtitle: Text(
              '${experiment.projectTitle} · ${experiment.start.clipTime}–${experiment.end.clipTime} · '
              '${experiment.isolator.isolatorName(context)}'
              '\n${l10n.x_y_extracted_z_rated(experiment.done, experiment.cuts, experiment.rated)}',
            ),
            isThreeLine: true,
            onTap: enabled ? () => onOpen(experiment.id) : null,
          ),
      ],
    );
  }
}

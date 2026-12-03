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
        for (final e in experiments)
          ListTile(
            key: ValueKey('experiment-${e.id}'),
            selected: openId == e.id,
            title: Text(e.name),
            subtitle: Text(
              '${e.projectTitle} · ${e.start.clipTime}–${e.end.clipTime} · '
              '${e.isolator.isolatorName(context)}'
              '\n${l10n.x_y_extracted_z_rated(e.done, e.cuts, e.rated)}',
            ),
            isThreeLine: true,
            onTap: enabled ? () => onOpen(e.id) : null,
          ),
      ],
    );
  }
}

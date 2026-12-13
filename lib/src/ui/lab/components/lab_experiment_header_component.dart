import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/model_size_extensions.dart';

class LabExperimentHeaderComponent extends StatelessWidget {
  const LabExperimentHeaderComponent({
    super.key,
    required this.experiment,
    required this.enabled,
    required this.onRename,
    required this.onDelete,
  });

  final LabExperimentEntity experiment;
  final bool enabled;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Padding(
      padding: const .fromLTRB(24, 16, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(experiment.name, style: context.textTheme.titleLarge),
                Text(
                  '${experiment.projectTitle} · '
                  '${experiment.start.clipTime}–${experiment.end.clipTime}'
                  ' · ${experiment.isolator.isolatorName(context)}',
                  style: TextStyle(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.rename,
            onPressed: enabled ? onRename : null,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            key: const ValueKey('lab-delete'),
            tooltip: l10n.delete_this_experiment,
            onPressed: enabled ? onDelete : null,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}

import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../domain/failures/server_busy_failure.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/model_size_extensions.dart';
import '../controllers/lab_cut_notes_store.dart';
import '../controllers/lab_store.dart';
import 'lab_clip_card_widget.dart';
import 'lab_cut_card_component.dart';
import 'lab_derive_enum.dart';

class LabExperimentComponent extends StatelessWidget {
  const LabExperimentComponent({
    super.key,
    required this.state,
    required this.experiment,
    required this.progress,
    required this.transport,
    required this.onRename,
    required this.onDelete,
    required this.onRun,
    required this.onDerive,
    required this.onHear,
    required this.onRate,
    required this.notesOf,
    required this.onNote,
    required this.onDeleteCut,
    required this.onCancelRunning,
  });

  final LabStoreReadyState state;
  final LabExperimentEntity experiment;
  final Widget progress;
  final Widget transport;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onRun;
  final void Function(LabDeriveEnum how, LabCutEntity? source) onDerive;
  final ValueChanged<String> onHear;
  final void Function(LabCutEntity cut, int stars) onRate;
  final LabCutNotesStore Function(String cutId) notesOf;
  final void Function(LabCutEntity cut, String notes) onNote;
  final ValueChanged<LabCutEntity> onDeleteCut;
  final VoidCallback onCancelRunning;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pending = experiment.pending.length;
    final failure = state.failure;
    final running = state.running;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Padding(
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
                onPressed: running ? null : onRename,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                key: const ValueKey('lab-delete'),
                tooltip: l10n.delete_this_experiment,
                onPressed: running ? null : onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
        Padding(
          padding: const .symmetric(horizontal: 24),
          child: running
              ? progress
              : Wrap(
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
                      onPressed: () => onDerive(LabDeriveEnum.sam, null),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.add_descriptions),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('lab-remove-drums'),
                      onPressed: () =>
                          onDerive(LabDeriveEnum.removeDrums, null),
                      icon: const Icon(Icons.filter_alt_outlined),
                      label: Text(l10n.remove_drums),
                    ),
                  ],
                ),
        ),
        if (failure case final ServerBusyFailure busy)
          Padding(
            padding: const .fromLTRB(24, 8, 24, 0),
            child: Row(
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    l10n.x_is_already_running_on_the_gpu(busy.task),
                    style: TextStyle(color: context.colorScheme.error),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('lab-cancel-running'),
                  onPressed: onCancelRunning,
                  icon: const Icon(Icons.close),
                  label: Text(l10n.cancel_it),
                ),
              ],
            ),
          )
        else if (failure != null)
          Padding(
            padding: const .fromLTRB(24, 8, 24, 0),
            child: Text(
              failure.toString(),
              style: TextStyle(color: context.colorScheme.error),
            ),
          ),
        const SizedBox(height: 8),
        transport,
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const .all(16),
            children: [
              LabClipCardWidget(
                heard: state.heard == LabStoreReadyState.clipId,
                enabled: !running,
                onHear: () => onHear(LabStoreReadyState.clipId),
                onDerive: (how) => onDerive(how, null),
              ),
              for (final (cut, depth) in experiment.tree)
                Padding(
                  padding: const .only(top: 8),
                  child: LabCutCardComponent(
                    key: ValueKey('cut-${cut.id}'),
                    cut: cut,
                    depth: depth,
                    source: experiment.cut(cut.parent),
                    onDerive: (how) => onDerive(how, cut),
                    heard: state.heard == cut.id,
                    enabled: !running,
                    onHear: () => onHear(cut.id),
                    onRate: (stars) => onRate(cut, stars),
                    notes: notesOf(cut.id),
                    onNote: (notes) => onNote(cut, notes),
                    onDelete: () => onDeleteCut(cut),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

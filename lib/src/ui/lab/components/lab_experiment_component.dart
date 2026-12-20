import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../controllers/lab_cut_notes_store.dart';
import '../controllers/lab_store.dart';
import 'lab_clip_card_widget.dart';
import 'lab_cut_card_component.dart';
import 'lab_derive_enum.dart';
import 'lab_experiment_actions_component.dart';
import 'lab_experiment_header_component.dart';
import 'lab_failure_notice_component.dart';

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

  final LabStoreSuccessState state;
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
    final pending = experiment.pending.length;
    final failure = state.failure;
    final isRunning = state.running;

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        LabExperimentHeaderComponent(
          experiment: experiment,
          enabled: !isRunning,
          onRename: onRename,
          onDelete: onDelete,
        ),
        Padding(
          padding: const .symmetric(horizontal: 24),
          child: isRunning
              ? progress
              : LabExperimentActionsComponent(
                  pending: pending,
                  onRun: onRun,
                  onDerive: (how) => onDerive(how, null),
                ),
        ),
        if (failure != null)
          LabFailureNoticeComponent(
            failure: failure,
            onCancelRunning: onCancelRunning,
          ),
        const SizedBox(height: 8),
        transport,
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const .all(16),
            children: [
              LabClipCardWidget(
                heard: state.heardId == LabStoreSuccessState.clipId,
                enabled: !isRunning,
                onHear: () => onHear(LabStoreSuccessState.clipId),
                onDerive: (how) => onDerive(how, null),
              ),

              for (final branch in experiment.tree)
                Padding(
                  padding: const .only(top: 8),
                  child: LabCutCardComponent(
                    key: ValueKey('cut-${branch.cut.id}'),
                    cut: branch.cut,
                    depth: branch.depth,
                    source: experiment.cut(branch.cut.parent),
                    onDerive: (how) => onDerive(how, branch.cut),
                    heard: state.heardId == branch.cut.id,
                    enabled: !isRunning,
                    onHear: () => onHear(branch.cut.id),
                    onRate: (stars) => onRate(branch.cut, stars),
                    notes: notesOf(branch.cut.id),
                    onNote: (notes) => onNote(branch.cut, notes),
                    onDelete: () => onDeleteCut(branch.cut),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

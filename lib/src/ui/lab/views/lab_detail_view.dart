import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../player/controllers/player_controller.dart';
import '../components/lab_derive_enum.dart';
import '../components/lab_experiment_component.dart';
import '../components/lab_progress_component.dart';
import '../components/lab_transport_component.dart';
import '../controllers/lab_controller.dart';
import '../controllers/lab_store.dart';

class LabDetailView extends StatelessWidget {
  const LabDetailView({
    super.key,
    required this.controller,
    required this.state,
    required this.onRename,
    required this.onDelete,
    required this.onDerive,
  });

  final LabController controller;
  final LabStoreSuccessState state;
  final ValueChanged<LabExperimentEntity> onRename;
  final VoidCallback onDelete;
  final void Function(LabDeriveEnum how, LabCutEntity? source) onDerive;

  @override
  Widget build(BuildContext context) {
    final player = controller.playerController;
    final experiment = state.openExperiment;

    if (experiment == null) {
      return Center(
        child: Text(
          context.l10n.pick_an_experiment_or_make_a_new_one,
          style: TextStyle(color: context.colorScheme.onSurfaceVariant),
        ),
      );
    }

    return LabExperimentComponent(
      state: state,
      experiment: experiment,
      progress: ValueListenableBuilder(
        valueListenable: controller.statusController.store,
        builder: (context, status, child) {
          return LabProgressComponent(
            status: status.status,
            cancelling: state.cancelling,
            onCancel: controller.cancel,
          );
        },
      ),
      transport: ValueListenableBuilder(
        valueListenable: player.store,
        builder: (context, playback, child) {
          return LabTransportComponent(
            player: playback,
            skipBy: playerSkip,
            onTogglePlay: player.togglePlay,
            onStop: player.stop,
            onSkip: player.skip,
            onSeek: player.seek,
          );
        },
      ),
      onRename: () => onRename(experiment),
      onDelete: onDelete,
      onRun: controller.run,
      onDerive: onDerive,
      onHear: controller.hear,
      onRate: controller.rate,
      notesOf: controller.store.notesOf,
      onNote: controller.note,
      onDeleteCut: controller.deleteCut,
      onCancelRunning: controller.cancelRunning,
    );
  }
}

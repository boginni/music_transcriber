import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import '../../app/extensions/failure_extensions.dart';
import '../../player/controllers/player_controller.dart';
import '../components/add_descriptions_dialog.dart';
import '../components/lab_derive_enum.dart';
import '../components/lab_derive_menu_widget.dart';
import '../components/lab_experiments_component.dart';
import '../components/lab_failure_component.dart';
import '../components/lab_loading_component.dart';
import '../components/new_experiment_dialog.dart';
import '../controllers/lab_controller.dart';
import '../controllers/lab_store.dart';
import '../views/lab_detail_view.dart';

class LabPage extends StatefulWidget {
  const LabPage({super.key, required this.controller});

  final LabController controller;

  @override
  State<LabPage> createState() => _LabPageState();
}

class _LabPageState extends State<LabPage> {
  LabController get controller => widget.controller;

  LabStore get store => controller.store;

  PlayerController get player => controller.playerController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      init();
    });
  }

  Future<void> init() async {
    await controller.init();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> onNew(LabStoreSuccessState state) async {
    controller.startNewExperiment(state.projects);
    final params = await showDialog<CreateLabExperimentParamsEntity>(
      context: context,
      builder: (context) {
        return NewExperimentDialog(store: store.newExperiment);
      },
    );

    if (params != null) {
      await controller.create(params);
    }
  }

  Future<void> onDerive(LabDeriveEnum how, LabCutEntity? source) async {
    if (how == LabDeriveEnum.removeDrums) {
      return controller.removeDrums(parent: source?.id);
    }

    controller.startAddingDescriptions();
    final lines = await showDialog<List<String>>(
      context: context,
      builder: (context) {
        return AddDescriptionsDialog(
          descriptions: store.addDescriptions,
          source: source == null ? null : labCutName(context, source),
        );
      },
    );

    if (lines != null) {
      await controller.addCuts(lines, parent: source?.id);
    }
  }

  Future<void> onRename(LabExperimentEntity experiment) async {
    final name = await NameDialog.show(
      context,
      title: context.l10n.rename,
      initial: experiment.name,
      label: context.l10n.name,
      saveLabel: context.l10n.rename,
      cancelLabel: context.l10n.cancel,
    );

    if (name != null) {
      await controller.rename(name);
    }
  }

  Future<void> onDelete() async {
    final isConfirmed = await ConfirmDialog.show(
      context,
      title: context.l10n.delete_this_experiment,
      content: context.l10n.its_clip_cuts_ratings_and_notes_will_be_removed,
      confirmLabel: context.l10n.delete,
      cancelLabel: context.l10n.cancel,
      confirmKey: const ValueKey('lab-delete-confirm'),
    );

    if (isConfirmed) {
      await controller.deleteOpen();
    }
  }

  Map<ShortcutActivator, VoidCallback> get shortcuts => {
    const SingleActivator(LogicalKeyboardKey.space): player.togglePlay,
    const SingleActivator(LogicalKeyboardKey.arrowDown): controller.hearNext,
    const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
        controller.hearNext(isBackwards: true),
    const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
        player.skip(-playerSkip),
    const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
        player.skip(playerSkip),

    for (var i = 1; i <= 5; i++)
      SingleActivator(LogicalKeyboardKey(0x30 + i)): () =>
          controller.rateHeard(i),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        focusNode: store.keys,
        autofocus: true,
        child: ValueListenableBuilder(
          valueListenable: store,
          builder: (context, state, child) {
            return Scaffold(
              appBar: AppBar(
                title: Text(l10n.sam_lab),
                actions: [
                  Padding(
                    padding: const .only(right: 12),
                    child: FilledButton.icon(
                      key: const ValueKey('lab-new'),
                      onPressed: state is LabStoreSuccessState
                          ? () => onNew(state)
                          : null,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.new_experiment),
                    ),
                  ),
                ],
              ),
              body: switch (state) {
                LabStoreInitialState() => const Offstage(),
                LabStoreLoadingState() => const LabLoadingComponent(),
                LabStoreFailureState(:final failure) => LabFailureComponent(
                  message: failure.message(context),
                  onRetry: controller.load,
                ),
                final LabStoreSuccessState ready => Row(
                  crossAxisAlignment: .stretch,
                  children: [
                    SizedBox(
                      width: 300,
                      child: LabExperimentsComponent(
                        experiments: ready.experiments,
                        openId: ready.openExperiment?.id,
                        enabled: !ready.running,
                        onOpen: controller.open,
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: LabDetailView(
                        controller: controller,
                        state: ready,
                        onRename: onRename,
                        onDelete: onDelete,
                        onDerive: onDerive,
                      ),
                    ),
                  ],
                ),
              },
            );
          },
        ),
      ),
    );
  }
}

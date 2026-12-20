import 'package:app_l10n/app_l10n.dart';
import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../../domain/failures/route_failures.dart';
import '../../app/extensions/failure_extensions.dart';
import '../../project/project_route.dart';
import '../../transcription_setup/transcription_setup_route.dart';
import '../components/clip_preview_widget.dart';
import '../components/own_parts_component.dart';
import '../components/instruments_choice_component.dart';
import '../components/instruments_failure_component.dart';
import '../components/instruments_loading_component.dart';
import '../controllers/instruments_controller.dart';
import '../controllers/instruments_store.dart';

class InstrumentsPage extends StatefulWidget {
  const InstrumentsPage({super.key, required this.controller});

  final InstrumentsController controller;

  @override
  State<InstrumentsPage> createState() => _InstrumentsPageState();
}

class _InstrumentsPageState extends State<InstrumentsPage> {
  InstrumentsController get controller => widget.controller;

  InstrumentsStore get store => controller.store;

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

  void onBack() {
    controller.pause();

    final hasPopped = context.maybePop();

    if (hasPopped == false && controller.projectId != null) {
      context.goToRoute(
        ProjectRoute(
          projectId: controller.projectId,
          selection: controller.range,
        ),
      );
    }
  }

  void onContinue(InstrumentsStoreSuccessState state) {
    controller.pause();
    context.pushRoute(
      TranscriptionSetupRoute(
        projectId: state.project.id,
        range: state.range,
        separation: state.separation,
        instrumentIds: state.sentInDetectionOrder,
        ownParts: state.sentOwn,
        analysisId: state.detection.manual ? null : state.detection.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final player = controller.playerController;

    return ListenableBuilder(
      listenable: Listenable.merge([store, store.filter, store.ownPrompt]),
      builder: (context, child) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              key: const ValueKey('to-project'),
              tooltip: l10n.project,
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
            ),
            title: Text(switch (store.state) {
              InstrumentsStoreSuccessState(:final project) => project.title,
              _ => l10n.choose_instruments,
            }),
          ),
          body: switch (store.state) {
            InstrumentsStoreInitialState() => const Offstage(),
            InstrumentsStoreLoadingState() =>
              const InstrumentsLoadingComponent(),
            InstrumentsStoreFailureState(:final failure) =>
              InstrumentsFailureComponent(
                message: failure.message(context),
                onRetry: failure is InvalidRouteParamsFailure
                    ? null
                    : controller.init,
              ),
            final InstrumentsStoreSuccessState success =>
              InstrumentsChoiceComponent(
                key: ValueKey(success.detection.id),
                state: success,
                preview: ValueListenableBuilder(
                  valueListenable: player.store,
                  builder: (context, playback, child) {
                    return ClipPreviewWidget(
                      recording: success.project.recording,
                      clip: success.range,
                      player: playback,
                      onPlay: controller.playPreview,
                      onPause: controller.pause,
                      onSeek: player.seek,
                    );
                  },
                ),
                onSeparation: controller.setSeparation,
                onChoose: (id, isChosen) =>
                    controller.choose(id, isChosen: isChosen),
                filter: store.filter,
                ownParts: OwnPartsComponent(
                  parts: success.own,
                  labels: success.labels,
                  name: store.ownName,
                  prompt: store.ownPrompt,
                  draftLabel: success.draftLabel,
                  canAdd: store.canAddOwn,
                  onLabel: controller.setDraftLabel,
                  onAdd: controller.addOwnPart,
                  onRemove: controller.removeOwnPart,
                ),
                onContinue: () => onContinue(success),
                onBack: onBack,
              ),
          },
        );
      },
    );
  }
}

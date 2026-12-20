import 'package:app_l10n/app_l10n.dart';
import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../../domain/failures/route_failures.dart';
import '../../app/extensions/failure_extensions.dart';
import '../../project/project_route.dart';
import '../../server_status/components/gpu_status_widget.dart';
import '../../server_status/components/server_busy_widget.dart';
import '../../sheet/sheet_route.dart';
import '../components/transcription_progress_component.dart';
import '../components/transcription_setup_component.dart';
import '../components/transcription_setup_failure_component.dart';
import '../components/transcription_setup_loading_component.dart';
import '../controllers/transcription_setup_controller.dart';
import '../controllers/transcription_setup_store.dart';

class TranscriptionSetupPage extends StatefulWidget {
  const TranscriptionSetupPage({super.key, required this.controller});

  final TranscriptionSetupController controller;

  @override
  State<TranscriptionSetupPage> createState() => _TranscriptionSetupPageState();
}

class _TranscriptionSetupPageState extends State<TranscriptionSetupPage> {
  TranscriptionSetupController get controller => widget.controller;

  TranscriptionSetupStore get store => controller.store;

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

  Future<void> onStart() async {
    final jobId = await controller.start();

    if (jobId != null && mounted) {
      context.goToRoute(SheetRoute(jobId: jobId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = controller.statusController.store;

    return ValueListenableBuilder(
      valueListenable: store,
      builder: (context, state, child) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              key: const ValueKey('to-project'),
              tooltip: l10n.project,
              onPressed: state is TranscriptionSetupStoreTranscribingState
                  ? null
                  : onBack,
              icon: const Icon(Icons.arrow_back),
            ),
            title: Text(switch (state) {
              TranscriptionSetupStoreSetupState(:final project) =>
                project.title,
              TranscriptionSetupStoreTranscribingState(:final setup) ||
              TranscriptionSetupStoreBusyState(
                :final setup,
              ) => setup.project.title,
              _ => l10n.transcribe,
            }),
            actions: [
              ValueListenableBuilder(
                valueListenable: status,
                builder: (context, statusStore, child) {
                  return GpuStatusWidget(
                    status: statusStore.status,
                    onFree: controller.statusController.freeGpu,
                  );
                },
              ),
              const SizedBox(width: 16),
            ],
          ),
          body: switch (state) {
            TranscriptionSetupStoreInitialState() => const Offstage(),
            TranscriptionSetupStoreLoadingState() =>
              const TranscriptionSetupLoadingComponent(),
            TranscriptionSetupStoreFailureState(:final failure) =>
              TranscriptionSetupFailureComponent(
                message: failure.message(context),
                onRetry: failure is InvalidRouteParamsFailure
                    ? null
                    : controller.load,
              ),
            final TranscriptionSetupStoreSetupState setup =>
              TranscriptionSetupComponent(
                state: setup,
                onTranscriber: controller.setTranscriber,
                onFast: controller.setFast,
                onIsolator: controller.setIsolator,
                onDefaultLabels: controller.setDefaultLabels,
                onLabels: controller.setLabels,
                onStart: onStart,
                onBack: onBack,
              ),
            TranscriptionSetupStoreTranscribingState(
              :final setup,
              cancelling: final isCancelling,
            ) =>
              ValueListenableBuilder(
                valueListenable: status,
                builder: (context, statusStore, child) {
                  return TranscriptionProgressComponent(
                    title: setup.project.title,
                    options: setup.options,
                    status: statusStore.status,
                    cancelling: isCancelling,
                    onCancel: controller.cancel,
                  );
                },
              ),
            TranscriptionSetupStoreBusyState(
              :final task,
              cancelling: final isCancelling,
            ) =>
              ValueListenableBuilder(
                valueListenable: status,
                builder: (context, statusStore, child) {
                  return ServerBusyWidget(
                    task: task,
                    status: statusStore.status,
                    cancelling: isCancelling,
                    onCancel: controller.cancelRunning,
                    onRetry: onStart,
                    onBack: controller.backToSetup,
                  );
                },
              ),
          },
        );
      },
    );
  }
}

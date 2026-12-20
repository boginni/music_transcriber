import 'package:app_l10n/app_l10n.dart';
import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/failures/route_failures.dart';
import '../../app/extensions/failure_extensions.dart';
import '../../instruments/instruments_route.dart';
import '../../project/project_route.dart';
import '../../server_status/components/gpu_status_widget.dart';
import '../../server_status/components/server_busy_widget.dart';
import '../../server_status/components/server_task_progress_widget.dart';
import '../components/analysis_failure_component.dart';
import '../components/analysis_loading_component.dart';
import '../components/analysis_setup_component.dart';
import '../controllers/analysis_controller.dart';
import '../controllers/analysis_store.dart';

class AnalysisPage extends StatefulWidget {
  const AnalysisPage({super.key, required this.controller});

  final AnalysisController controller;

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage> {
  AnalysisController get controller => widget.controller;

  AnalysisStore get store => controller.store;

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

  Future<void> openInstruments(String analysisId) async {
    await context.pushRoute(
      InstrumentsRoute(
        projectId: controller.projectId,
        range: controller.range,
        analysisId: analysisId,
      ),
    );

    if (mounted) {
      await controller.load();
    }
  }

  Future<void> onStart() async {
    final analysisId = await controller.analyze();

    if (analysisId != null && mounted) {
      await openInstruments(analysisId);
    }
  }

  void onUse(AnalysisSummaryEntity analysis) => openInstruments(analysis.id);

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
              onPressed: state is AnalysisStoreDetectingState ? null : onBack,
              icon: const Icon(Icons.arrow_back),
            ),
            title: Text(switch (state) {
              AnalysisStoreSetupState(:final project) => project.title,
              AnalysisStoreDetectingState(:final setup) ||
              AnalysisStoreBusyState(:final setup) => setup.project.title,
              _ => l10n.detect_instruments,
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
            AnalysisStoreInitialState() => const Offstage(),
            AnalysisStoreLoadingState() => const AnalysisLoadingComponent(),
            AnalysisStoreFailureState(:final failure) =>
              AnalysisFailureComponent(
                message: failure.message(context),
                onRetry: failure is InvalidRouteParamsFailure
                    ? null
                    : controller.load,
              ),
            final AnalysisStoreSetupState setup => AnalysisSetupComponent(
              range: setup.range,
              detector: setup.detector,
              previous: setup.previous,
              onDetector: controller.setDetector,
              onStart: onStart,
              onUse: onUse,
              onBack: onBack,
            ),
            AnalysisStoreDetectingState(
              :final setup,
              cancelling: final isCancelling,
            ) =>
              ValueListenableBuilder(
                valueListenable: status,
                builder: (context, statusStore, child) {
                  return ServerTaskProgressWidget(
                    title: l10n.detecting_instruments_in_x(setup.project.title),
                    status: statusStore.status,
                    cancelling: isCancelling,
                    onCancel: controller.cancel,
                  );
                },
              ),
            AnalysisStoreBusyState(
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

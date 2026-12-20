import 'package:app_l10n/app_l10n.dart';
import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/failures/route_failures.dart';
import '../../app/extensions/failure_extensions.dart';
import '../../player/controllers/player_controller.dart';
import '../../project/project_route.dart';
import '../../projects/projects_route.dart';
import '../../server_status/components/gpu_status_widget.dart';
import '../../server_status/components/server_busy_widget.dart';
import '../components/sheet_failure_component.dart';
import '../components/sheet_loading_component.dart';
import '../controllers/sheet_controller.dart';
import '../controllers/sheet_store.dart';
import '../controllers/sheet_view_store.dart';
import '../views/sheet_workspace_view.dart';

class SheetPage extends StatefulWidget {
  const SheetPage({super.key, required this.controller});

  final SheetController controller;

  @override
  State<SheetPage> createState() => _SheetPageState();
}

class _SheetPageState extends State<SheetPage> {
  SheetController get controller => widget.controller;

  SheetStore get store => controller.store;

  SheetViewStore get viewStore => controller.viewStore;

  PlayerController get player => controller.playerController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      init();
    });
  }

  Future<void> init() async {
    final l10n = context.l10n;

    await controller.init(
      letterNames: l10n.c_d_e_f_g_a_b.split(','),
      solfegeNames: l10n.do_re_mi_fa_sol_la_si.split(','),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void onBack(SheetStoreState state) {
    final sheet = switch (state) {
      SheetStoreReadyState(:final sheet) => sheet,
      _ => null,
    };

    if (sheet?.projectId case final projectId?) {
      context.goToRoute(
        ProjectRoute(projectId: projectId, selection: sheet!.clip),
      );
    } else {
      context.goToRoute(ProjectsRoute());
    }
  }

  Map<ShortcutActivator, VoidCallback> get shortcuts {
    void whenLoaded(VoidCallback action) {
      if (player.store.state.isEmpty == false) {
        action();
      }
    }

    return {
      const SingleActivator(LogicalKeyboardKey.space): () =>
          whenLoaded(player.togglePlay),
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
          whenLoaded(() => controller.skipBars(-1)),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
          whenLoaded(() => controller.skipBars(1)),
      const SingleActivator(LogicalKeyboardKey.equal, control: true):
          controller.zoomIn,
      const SingleActivator(LogicalKeyboardKey.numpadAdd, control: true):
          controller.zoomIn,
      const SingleActivator(LogicalKeyboardKey.minus, control: true):
          controller.zoomOut,
      const SingleActivator(LogicalKeyboardKey.numpadSubtract, control: true):
          controller.zoomOut,
      const SingleActivator(LogicalKeyboardKey.digit0, control: true):
          controller.resetZoom,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        autofocus: true,
        child: ValueListenableBuilder(
          valueListenable: store,
          builder: (context, state, child) {
            return Scaffold(
              appBar: AppBar(
                leading: IconButton(
                  key: const ValueKey('to-project'),
                  tooltip: l10n.project,
                  onPressed:
                      state is SheetStoreInitialState ||
                          state is SheetStoreLoadingState
                      ? null
                      : () => onBack(state),
                  icon: const Icon(Icons.arrow_back),
                ),
                title: Text(l10n.music_transcriber),
                actions: [
                  ValueListenableBuilder(
                    valueListenable: controller.statusController.store,
                    builder: (context, status, child) {
                      return GpuStatusWidget(
                        status: status.status,
                        onFree: controller.statusController.freeGpu,
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: l10n.projects,
                    onPressed: () => context.goToRoute(ProjectsRoute()),
                    icon: const Icon(Icons.home_outlined),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              body: switch (state) {
                SheetStoreInitialState() => const Offstage(),
                SheetStoreLoadingState() => const SheetLoadingComponent(),
                SheetStoreFailureState(:final failure) => SheetFailureComponent(
                  message: failure.message(context),
                  onRetry: failure is InvalidRouteParamsFailure
                      ? null
                      : controller.load,
                ),
                SheetStoreBusyState(
                  :final task,
                  cancelling: final isCancelling,
                ) =>
                  ValueListenableBuilder(
                    valueListenable: controller.statusController.store,
                    builder: (context, status, child) {
                      return ServerBusyWidget(
                        task: task,
                        status: status.status,
                        cancelling: isCancelling,
                        onCancel: controller.cancelRunning,
                        onRetry: controller.transcribeDrums,
                        onBack: controller.backToSheet,
                      );
                    },
                  ),
                final SheetStoreReadyState ready => ValueListenableBuilder(
                  valueListenable: viewStore,
                  builder: (context, view, child) {
                    return SheetWorkspaceView(
                      controller: controller,
                      ready: ready,
                      view: view,
                    );
                  },
                ),
              },
            );
          },
        ),
      ),
    );
  }
}

import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../lab/lab_route.dart';
import '../../project/project_route.dart';
import '../../server_status/components/gpu_status_widget.dart';
import '../../server_status/components/server_process_widget.dart';
import '../components/projects_creating_component.dart';
import '../components/projects_empty_component.dart';
import '../components/projects_failure_component.dart';
import '../components/projects_loading_component.dart';
import '../components/projects_success_component.dart';
import '../controllers/projects_controller.dart';
import '../controllers/projects_store.dart';

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key, required this.controller});

  final ProjectsController controller;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  ProjectsController get controller => widget.controller;

  ProjectsStore get store => controller.store;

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

  Future<void> onCreate() async {
    final projectId = await controller.create(
      fileTypeLabel: context.l10n.audio,
    );

    if (projectId != null && mounted) {
      context.goToRoute(ProjectRoute(projectId: projectId));
    }
  }

  void onOpen(ProjectSummaryEntity project) {
    context.goToRoute(ProjectRoute(projectId: project.id));
  }

  Future<void> onDelete(ProjectSummaryEntity project) async {
    final isConfirmed = await ConfirmDialog.show(
      context,
      title: context.l10n.delete_this_project,
      content: context.l10n
          .x_its_recording_and_all_its_detections_will_be_removed(
            project.title,
          ),
      confirmLabel: context.l10n.delete,
      cancelLabel: context.l10n.cancel,
    );

    if (isConfirmed) {
      await controller.delete(project.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return ValueListenableBuilder(
      valueListenable: store,
      builder: (context, state, child) {
        final isCreating = state is ProjectsStoreCreatingState;

        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.music_transcriber),
            actions: [
              ListenableBuilder(
                listenable: Listenable.merge([
                  controller.processController.store,
                  controller.statusController.store,
                ]),
                builder: (context, child) {
                  return ServerProcessWidget(
                    process: controller.processController.store.state,
                    online: controller.statusController.store.status != null,
                    onStart: controller.processController.start,
                    onStop: controller.processController.stop,
                    onRestart: controller.processController.restart,
                  );
                },
              ),
              const SizedBox(width: 8),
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
                key: const ValueKey('open-lab'),
                tooltip: l10n.sam_lab_try_descriptions_on_a_clip,
                onPressed: isCreating
                    ? null
                    : () => context.pushRoute(LabRoute()),
                icon: const Icon(Icons.science_outlined),
              ),
              Padding(
                padding: const .only(left: 4, right: 12),
                child: FilledButton.icon(
                  key: const ValueKey('new-project'),
                  onPressed: isCreating ? null : onCreate,
                  icon: const Icon(Icons.library_music),
                  label: Text(l10n.new_project),
                ),
              ),
            ],
          ),
          body: switch (state) {
            ProjectsStoreInitialState() => const Offstage(),
            ProjectsStoreCreatingState(:final title) =>
              ProjectsCreatingComponent(title: title),
            ProjectsStoreLoadingState() => const ProjectsLoadingComponent(),
            ProjectsStoreFailureState(:final failure) =>
              ProjectsFailureComponent(
                failure: failure,
                onRetry: controller.load,
              ),
            ProjectsStoreEmptyState() => const ProjectsEmptyComponent(),
            ProjectsStoreSuccessState(:final projects) =>
              ProjectsSuccessComponent(
                projects: projects,
                onOpen: onOpen,
                onDelete: onDelete,
              ),
          },
        );
      },
    );
  }
}

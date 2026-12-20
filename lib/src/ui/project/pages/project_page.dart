import 'package:app_l10n/app_l10n.dart';
import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import '../../../domain/failures/route_failures.dart';
import '../../analysis/analysis_route.dart';
import '../../app/extensions/failure_extensions.dart';
import '../../instruments/instruments_route.dart';
import '../../player/controllers/player_controller.dart';
import '../../projects/projects_route.dart';
import '../../server_status/components/gpu_status_widget.dart';
import '../../sheet/sheet_route.dart';
import '../../transcription_setup/transcription_setup_route.dart';
import '../components/project_actions_params.dart';
import '../components/project_failure_component.dart';
import '../components/project_loading_component.dart';
import '../components/project_success_component.dart';
import '../components/recording_clip_component.dart';
import '../controllers/project_controller.dart';
import '../controllers/project_store.dart';

class ProjectPage extends StatefulWidget {
  const ProjectPage({super.key, required this.controller});

  final ProjectController controller;

  @override
  State<ProjectPage> createState() => _ProjectPageState();
}

class _ProjectPageState extends State<ProjectPage> {
  ProjectController get controller => widget.controller;

  ProjectStore get store => controller.store;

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

  late final actions = ProjectActionsParams(
    onRename: controller.rename,
    onDelete: onDelete,
    onSelectClip: controller.select,
    onRenameClip: (clip, name) => controller.renameClip(clip.id, name),
    onDeleteClip: (clip) => controller.deleteClip(clip.id),
    onOpenAnalysis: onOpenAnalysis,
    onRenameAnalysis: (analysis, name) =>
        controller.renameAnalysis(analysis.id, name),
    onDeleteAnalysis: (analysis) => controller.deleteAnalysis(analysis.id),
    onOpenTranscription: (job) => context.goToRoute(SheetRoute(jobId: job.id)),
    onRenameTranscription: (job, name) =>
        controller.renameTranscription(job.id, name),
    onDeleteTranscription: (job) => controller.deleteTranscription(job.id),
  );

  Future<void> onDelete() async {
    final hasDeleted = await controller.delete();

    if (hasDeleted && mounted) {
      context.goToRoute(ProjectsRoute());
    }
  }

  Future<void> push(AppRoute route) async {
    controller.pause();
    await context.pushRoute(route);

    if (mounted) {
      await controller.load();
    }
  }

  void onOpenAnalysis(AnalysisSummaryEntity analysis) {
    final state = store.state;

    if (state is! ProjectStoreSuccessState) {
      return;
    }

    push(
      InstrumentsRoute(
        projectId: state.project.id,
        range: state.project.clip(analysis.clipId),
        analysisId: analysis.id,
      ),
    );
  }

  void onAnalyze(ProjectEntity project, ClipEntity range) {
    push(AnalysisRoute(projectId: project.id, range: range));
  }

  void onChooseInstruments(ProjectEntity project, ClipEntity range) {
    push(InstrumentsRoute(projectId: project.id, range: range));
  }

  void onTranscribeRaw(ProjectEntity project, ClipEntity range) {
    push(
      TranscriptionSetupRoute(
        projectId: project.id,
        range: range,
        separation: SeparationModeEnum.none,
      ),
    );
  }

  void onTranscribeStems(ProjectEntity project, ClipEntity range) {
    push(
      TranscriptionSetupRoute(
        projectId: project.id,
        range: range,
        separation: SeparationModeEnum.stems,
      ),
    );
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
          whenLoaded(() => player.skip(-playerSkip)),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
          whenLoaded(() => player.skip(playerSkip)),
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
                  key: const ValueKey('to-projects'),
                  tooltip: l10n.projects,
                  onPressed: () => context.goToRoute(ProjectsRoute()),
                  icon: const Icon(Icons.close),
                ),
                title: Text(switch (state) {
                  ProjectStoreSuccessState(:final project) => project.title,
                  _ => l10n.projects,
                }),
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
                  const SizedBox(width: 16),
                ],
              ),
              body: switch (state) {
                ProjectStoreInitialState() => const Offstage(),
                ProjectStoreLoadingState() => const ProjectLoadingComponent(),
                ProjectStoreFailureState(:final failure) =>
                  ProjectFailureComponent(
                    message: failure.message(context),
                    onRetry: failure is InvalidRouteParamsFailure
                        ? null
                        : controller.load,
                  ),
                ProjectStoreSuccessState(:final project, :final selection) =>
                  ProjectSuccessComponent(
                    project: project,
                    selection: selection,
                    actions: actions,
                    waveform: ValueListenableBuilder(
                      valueListenable: player.store,
                      builder: (context, playback, child) {
                        return RecordingClipComponent(
                          recording: project.recording,
                          selection: selection,
                          player: playback,
                          skipBy: playerSkip,
                          onSelect: controller.selectBetween,
                          onTogglePlay: player.togglePlay,
                          onStop: player.stop,
                          onSkip: player.skip,
                          onSeek: player.seek,
                          onPlayClip: () =>
                              player.playRange(selection.start, selection.end),
                          onAnalyze: () => onAnalyze(project, selection),
                          onTranscribeRaw: () =>
                              onTranscribeRaw(project, selection),
                          onTranscribeStems: () =>
                              onTranscribeStems(project, selection),
                          onChooseInstruments: () =>
                              onChooseInstruments(project, selection),
                        );
                      },
                    ),
                  ),
              },
            );
          },
        ),
      ),
    );
  }
}

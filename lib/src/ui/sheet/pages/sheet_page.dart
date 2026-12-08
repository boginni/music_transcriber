import 'package:sheet_music/sheet_music.dart';
import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/failure_extensions.dart';
import '../../player/controllers/player_controller.dart';
import '../../project/project_route.dart';
import '../../projects/projects_route.dart';
import '../../server_status/components/gpu_status_widget.dart';
import '../../server_status/components/server_busy_widget.dart';
import '../components/edit_history_bar_component.dart';
import '../components/mixer_component.dart';
import '../components/player_bar_component.dart';
import '../components/sheet_desk_component.dart';
import '../components/sheet_failure_component.dart';
import '../components/sheet_info_component.dart';
import '../components/sheet_loading_component.dart';
import '../components/sheet_parts_component.dart';
import '../components/sheet_view_bar_component.dart';
import '../controllers/sheet_controller.dart';
import '../controllers/sheet_panel_enum.dart';
import '../controllers/sheet_store.dart';
import '../controllers/sheet_view_store.dart';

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

  Future<void> onTypeTempo(TimingEntity timing, double speed) async {
    final l10n = context.l10n;
    final typed = await NameDialog.show(
      context,
      title: l10n.playback_tempo,
      initial: '${timing.bpmAt(speed)}',
      label: l10n.bpm,
      hint: l10n.the_original_is_x_bpm(timing.bpmAt(1)),
      saveLabel: l10n.use_this_tempo,
      cancelLabel: l10n.cancel,
      isRequired: true,
    );
    if (typed != null) {
      await controller.setTypedTempo(typed);
    }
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
      if (!player.store.state.isEmpty) {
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
          builder: (context, state, child) => Scaffold(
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
                  builder: (context, status, child) => GpuStatusWidget(
                    status: status.status,
                    onFree: controller.statusController.freeGpu,
                  ),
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
              SheetStoreInvalidParamsState() => SheetFailureComponent(
                message: l10n.this_link_is_not_valid,
              ),
              SheetStoreFailureState(:final failure) => SheetFailureComponent(
                message: failure.message(context),
                onRetry: controller.load,
              ),
              SheetStoreBusyState(:final task, :final cancelling) =>
                ValueListenableBuilder(
                  valueListenable: controller.statusController.store,
                  builder: (context, status, child) => ServerBusyWidget(
                    task: task,
                    status: status.status,
                    cancelling: cancelling,
                    onCancel: controller.cancelRunning,
                    onRetry: controller.transcribeDrums,
                    onBack: controller.backToSheet,
                  ),
                ),
              final SheetStoreReadyState ready => ValueListenableBuilder(
                valueListenable: viewStore,
                builder: (context, view, child) => workspace(ready, view),
              ),
            },
          ),
        ),
      ),
    );
  }

  Widget workspace(SheetStoreReadyState ready, SheetViewStoreState view) {
    final sheet = ready.sheet;
    final panel = view.panel;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        SheetViewBarComponent(
          state: view,
          onNoteNames: controller.setNoteNames,
          onNaming: controller.setNaming,
          onFollow: controller.setFollow,
          onHorizontal: controller.setHorizontal,
          onWidth: controller.setWidth,
          onZoomIn: controller.zoomIn,
          onZoomOut: controller.zoomOut,
          onResetZoom: controller.resetZoom,
        ),
        const Divider(height: 1),
        Expanded(
          child: Row(
            crossAxisAlignment: .stretch,
            children: [
              rail(panel),
              const VerticalDivider(width: 1),
              if (panel != null) ...[
                SizedBox(
                  key: ValueKey('panel-${panel.name}'),
                  width: 340,
                  child: ListView(
                    padding: const .all(16),
                    children: [panelContent(panel, ready, view)],
                  ),
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(
                child: SheetDeskComponent(
                  sheet: sheet,
                  view: view,
                  player: player.store,
                  scoreController: controller.scoreController,
                  onSeek: player.seek,
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        ValueListenableBuilder(
          valueListenable: player.store,
          builder: (context, playback, child) => PlayerBarComponent(
            player: playback,
            timing: sheet.timing,
            onTogglePlay: player.togglePlay,
            onStop: player.stop,
            onBarBack: () => controller.skipBars(-1),
            onBarForward: () => controller.skipBars(1),
            onSeek: player.seek,
            onSlower: () => controller.nudgeTempo(-1),
            onFaster: () => controller.nudgeTempo(1),
            onTypeTempo: () => onTypeTempo(sheet.timing, playback.speed),
            onResetTempo: controller.resetTempo,
          ),
        ),
      ],
    );
  }

  Widget rail(SheetPanelEnum? open) {
    final l10n = context.l10n;
    const panels = SheetPanelEnum.values;
    return NavigationRail(
      selectedIndex: open == null ? null : panels.indexOf(open),
      labelType: NavigationRailLabelType.all,
      onDestinationSelected: (i) => controller.setPanel(panels[i]),
      destinations: [
        for (final p in panels)
          switch (p) {
            SheetPanelEnum.instruments => NavigationRailDestination(
              icon: const Icon(Icons.piano_outlined),
              selectedIcon: const Icon(Icons.piano),
              label: Text(l10n.instruments),
            ),
            SheetPanelEnum.cleanup => NavigationRailDestination(
              icon: const Icon(Icons.auto_fix_high_outlined),
              selectedIcon: const Icon(Icons.auto_fix_high),
              label: Text(l10n.post_processing),
            ),
            SheetPanelEnum.info => NavigationRailDestination(
              icon: const Icon(Icons.info_outline),
              selectedIcon: const Icon(Icons.info),
              label: Text(l10n.info),
            ),
          },
      ],
    );
  }

  Widget panelContent(
    SheetPanelEnum panel,
    SheetStoreReadyState ready,
    SheetViewStoreState view,
  ) {
    final sheet = ready.sheet;
    final history = sheet.history;
    return switch (panel) {
      SheetPanelEnum.instruments => ValueListenableBuilder(
        valueListenable: player.store,
        builder: (context, playback, child) => MixerComponent(
          tracks: playback.tracks,
          sound: playback.sound,
          onSound: player.setSound,
          view: view,
          instruments: playback.instruments,
          notes: {for (final p in sheet.parts) p.id: p.noteCount},
          partColors: ScoreColors.of(
            context.colorScheme,
            [for (final p in sheet.parts) p.id],
          ).parts,
          onHideMuted: controller.setHideMuted,
          onHideDisabled: controller.setHideDisabled,
          onShow: (id, shown) => controller.setShown(id, shown: shown),
          onSource: controller.setSource,
          onVolume: player.setVolume,
          onInstrument: controller.setInstrument,
          onTranscribeDrums: controller.transcribeDrums,
        ),
      ),
      SheetPanelEnum.cleanup => Column(
        crossAxisAlignment: .stretch,
        spacing: 16,
        children: [
          SheetPartsComponent(
            state: ready,
            onPart: (id, selected) =>
                controller.setPart(id, selected: selected),
            onSimplify: controller.setSimplify,
            onApply: controller.rescore,
          ),
          if (history != null && ready.steps.isNotEmpty) ...[
            const Divider(height: 1),
            EditHistoryBarComponent(
              title: sheet.title,
              history: history,
              steps: ready.steps,
              enabled: true,
              settingValue: store.stepSetting,
              onStep: (id, value) => controller.runStep(id, value: value),
              onRestore: controller.restoreVersion,
              onUndo: controller.undo,
            ),
          ],
        ],
      ),
      SheetPanelEnum.info => SheetInfoComponent(
        sheet: sheet,
        onOpenExternally: controller.listenExternally,
      ),
    };
  }
}

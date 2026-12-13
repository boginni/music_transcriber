import 'package:sheet_music/sheet_music.dart';
import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../components/player_bar_component.dart';
import '../components/sheet_desk_component.dart';
import '../components/sheet_panel_rail_component.dart';
import '../components/sheet_view_bar_component.dart';
import '../controllers/sheet_controller.dart';
import '../controllers/sheet_store.dart';
import '../controllers/sheet_view_store.dart';
import 'sheet_panel_view.dart';

class SheetWorkspaceView extends StatelessWidget {
  const SheetWorkspaceView({
    super.key,
    required this.controller,
    required this.ready,
    required this.view,
  });

  final SheetController controller;
  final SheetStoreReadyState ready;
  final SheetViewStoreState view;

  Future<void> _typeTempo(
    BuildContext context,
    TimingEntity timing,
    double speed,
  ) async {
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
  Widget build(BuildContext context) {
    final player = controller.playerController;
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
              SheetPanelRailComponent(
                openPanel: panel,
                onPanel: controller.setPanel,
              ),
              const VerticalDivider(width: 1),
              if (panel != null) ...[
                SizedBox(
                  key: ValueKey('panel-${panel.name}'),
                  width: 340,
                  child: ListView(
                    padding: const .all(16),
                    children: [
                      SheetPanelView(
                        controller: controller,
                        panel: panel,
                        ready: ready,
                        view: view,
                      ),
                    ],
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
          builder: (context, playback, child) {
            return PlayerBarComponent(
              player: playback,
              timing: sheet.timing,
              onTogglePlay: player.togglePlay,
              onStop: player.stop,
              onBarBack: () => controller.skipBars(-1),
              onBarForward: () => controller.skipBars(1),
              onSeek: player.seek,
              onSlower: () => controller.nudgeTempo(-1),
              onFaster: () => controller.nudgeTempo(1),
              onTypeTempo: () =>
                  _typeTempo(context, sheet.timing, playback.speed),
              onResetTempo: controller.resetTempo,
            );
          },
        ),
      ],
    );
  }
}

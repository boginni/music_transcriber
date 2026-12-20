import 'package:sheet_music/sheet_music.dart';
import 'package:flutter/material.dart';
import '../../app/extensions/context_extensions.dart';
import '../components/edit_history_bar_component.dart';
import '../components/mixer_component.dart';
import '../components/sheet_info_component.dart';
import '../components/sheet_parts_component.dart';
import '../controllers/sheet_controller.dart';
import '../controllers/sheet_panel_enum.dart';
import '../controllers/sheet_store.dart';
import '../controllers/sheet_view_store.dart';

class SheetPanelView extends StatelessWidget {
  const SheetPanelView({
    super.key,
    required this.controller,
    required this.panel,
    required this.ready,
    required this.view,
  });

  final SheetController controller;
  final SheetPanelEnum panel;
  final SheetStoreReadyState ready;
  final SheetViewStoreState view;

  @override
  Widget build(BuildContext context) {
    final player = controller.playerController;
    final sheet = ready.sheet;
    final history = sheet.history;

    return switch (panel) {
      SheetPanelEnum.instruments => ValueListenableBuilder(
        valueListenable: player.store,
        builder: (context, playback, child) {
          return MixerComponent(
            tracks: playback.tracks,
            sound: playback.sound,
            onSound: player.setSound,
            view: view,
            instruments: playback.instruments,
            notes: {for (final part in sheet.parts) part.id: part.noteCount},
            partColors: ScoreColors.of(
              context.colorScheme,
              [for (final part in sheet.parts) part.id],
            ).parts,
            onHideMuted: controller.setHideMuted,
            onHideDisabled: controller.setHideDisabled,
            onShow: (id, isShown) => controller.setShown(id, isShown: isShown),
            onSource: controller.setSource,
            onVolume: player.setVolume,
            onInstrument: controller.setInstrument,
            onTranscribeDrums: controller.transcribeDrums,
          );
        },
      ),
      SheetPanelEnum.cleanup => Column(
        crossAxisAlignment: .stretch,
        spacing: 16,
        children: [
          SheetPartsComponent(
            state: ready,
            onPart: (id, isSelected) =>
                controller.setPart(id, isSelected: isSelected),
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
              settingValue: controller.store.stepSetting,
              onStep: (id, settingValue) =>
                  controller.runStep(id, settingValue: settingValue),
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

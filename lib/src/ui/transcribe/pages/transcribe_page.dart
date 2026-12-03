import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:custom_go_router/custom_go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../lab/lab_route.dart';
import '../components/edit_history_bar_component.dart';
import '../components/gpu_status_component.dart';
import '../components/clip_analysis_component.dart';
import '../components/library_list_component.dart';
import '../components/analyze_setup_component.dart';
import '../components/player_panel_component.dart';
import '../components/project_component.dart';
import '../components/recording_clip_component.dart';
import '../components/score/score_colors.dart';
import '../components/score/score_view_component.dart';
import '../components/sheet_header_component.dart';
import '../components/sheet_options_bar_component.dart';
import '../components/transcribe_failure_component.dart';
import '../components/transcribe_setup_component.dart';
import '../components/transcribe_progress_component.dart';
import '../components/transcribe_welcome_component.dart';
import '../components/transport_component.dart';
import '../controllers/library_store.dart';
import '../controllers/player_controller.dart';
import '../controllers/server_status_store.dart';
import '../controllers/player_store.dart';
import '../controllers/sheet_options_store.dart';
import '../controllers/transcribe_controller.dart';
import '../controllers/transcribe_store.dart';

/// Projects (one per recording): select parts of it, have the local server
/// analyze and transcribe them, then read and play the sheet music (drawn
/// and synthesized by the app).
class TranscribePage extends StatefulWidget {
  const TranscribePage({super.key, required this.controller});

  final TranscribeController controller;

  @override
  State<TranscribePage> createState() => _TranscribePageState();
}

class _TranscribePageState extends State<TranscribePage> {
  TranscribeController get controller => widget.controller;

  TranscribeStore get store => controller.store;

  PlayerController get player => controller.playerController;

  LibraryStore get libraryStore => controller.libraryController.store;

  ServerStatusStore get statusStore => controller.statusController.store;

  SheetOptionsStore get sheetOptions => controller.sheetOptionsStore;

  /// Parts left off the sheet: hidden with their eye, and (if chosen)
  /// muted in the mixer. Updated only when it changes, not on every
  /// playback tick.
  final _sheetHidden = ValueNotifier<Set<String>>(const {});

  /// Tracks that play but aren't on the sheet.
  static const _notAPart = {MixTrack.mixId, MixTrack.drumsId};

  void _updateSheetHidden() {
    final hidden = {
      ...sheetOptions.hiddenParts,
      if (sheetOptions.hideMuted)
        for (final t in player.store.tracks)
          if (t.source == TrackSource.off && !_notAPart.contains(t.id)) t.id,
    };
    if (!setEquals(hidden, _sheetHidden.value)) {
      _sheetHidden.value = hidden;
    }
  }

  @override
  void initState() {
    super.initState();
    player.store.addListener(_updateSheetHidden);
    sheetOptions.addListener(_updateSheetHidden);
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      init();
    });
  }

  Future<void> init() async {
    await controller.init();
  }

  @override
  void dispose() {
    player.store.removeListener(_updateSheetHidden);
    sheetOptions.removeListener(_updateSheetHidden);
    _sheetHidden.dispose();
    controller.dispose();
    super.dispose();
  }

  Future<void> onDeleteProject(ProjectSummaryEntity project) async {
    if (await confirmDeleteProject(context, project.title)) {
      await controller.libraryController.delete(project.id);
    }
  }

  Widget library() {
    return ValueListenableBuilder(
      valueListenable: libraryStore,
      builder: (context, state, child) => LibraryListComponent(
        state: state,
        onOpen: controller.openProject,
        onDelete: onDeleteProject,
        onRetry: controller.libraryController.load,
      ),
    );
  }

  late final _projectActions = ProjectActions(
    onRenameProject: controller.renameProject,
    onDeleteProject: controller.deleteProject,
    onSelectClip: controller.selectClip,
    onRenameClip: controller.renameClip,
    onDeleteClip: controller.deleteClip,
    onOpenAnalysis: controller.openAnalysis,
    onRenameAnalysis: controller.renameAnalysis,
    onDeleteAnalysis: controller.deleteAnalysis,
    onOpenTranscription: controller.open,
    onRenameTranscription: controller.renameTranscription,
    onDeleteTranscription: controller.deleteTranscription,
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        store,
        controller.optionsStore,
        controller.sheetOptionsStore,
      ]),
      builder: (context, child) {
        final sheet = store.sheet;
        final busy = store.isBusy;
        return CallbackShortcuts(
          bindings: _transportKeys(),
          child: Focus(
            autofocus: true,
            child: _scaffold(context, sheet, busy),
          ),
        );
      },
    );
  }

  /// Space plays/pauses, ← → jump back/forward (when there's audio).
  Map<ShortcutActivator, VoidCallback> _transportKeys() {
    void when(VoidCallback action) {
      if (player.store.length > Duration.zero) {
        action();
      }
    }

    return {
      const SingleActivator(LogicalKeyboardKey.space): () =>
          when(player.togglePlay),
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
          when(() => player.skip(-TransportComponent.skip)),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
          when(() => player.skip(TransportComponent.skip)),
      const SingleActivator(LogicalKeyboardKey.equal, control: true):
          sheetOptions.zoomIn,
      const SingleActivator(LogicalKeyboardKey.numpadAdd, control: true):
          sheetOptions.zoomIn,
      const SingleActivator(LogicalKeyboardKey.minus, control: true):
          sheetOptions.zoomOut,
      const SingleActivator(LogicalKeyboardKey.numpadSubtract, control: true):
          sheetOptions.zoomOut,
      const SingleActivator(LogicalKeyboardKey.digit0, control: true):
          sheetOptions.resetZoom,
    };
  }

  /// A project, analyzing, choosing, transcribing: their own page.
  bool get _inProject => switch (store.state) {
    TranscribeOpeningState() ||
    TranscribeProjectState() ||
    TranscribeDetectingState() ||
    TranscribeChoosingState() ||
    TranscribeAnalyzeSetupState() ||
    TranscribeSetupState() ||
    TranscribeTranscribingState() => true,
    _ => false,
  };

  String? get _projectTitle => switch (store.state) {
    TranscribeProjectState(:final choice) ||
    TranscribeChoosingState(:final choice) ||
    TranscribeAnalyzeSetupState(:final choice) ||
    TranscribeSetupState(:final choice) => choice.project.title,
    _ => null,
  };

  Widget _gpu() => ListenableBuilder(
    listenable: statusStore,
    builder: (context, child) => GpuStatusComponent(
      status: statusStore.status,
      onFree: controller.statusController.freeGpu,
    ),
  );

  /// The project subpages (analysis, choosing, setup) go back to the
  /// project; the project itself closes to the projects.
  bool get _inProjectSubpage => switch (store.state) {
    TranscribeChoosingState() ||
    TranscribeAnalyzeSetupState() ||
    TranscribeSetupState() ||
    TranscribeDetectingState() ||
    TranscribeTranscribingState() => true,
    _ => false,
  };

  Widget _scaffold(BuildContext context, SheetEntity? sheet, bool busy) {
    final l10n = context.l10n;
    if (_inProject) {
      return Scaffold(
        key: const ValueKey('project'),
        appBar: AppBar(
          leading: _inProjectSubpage
              ? IconButton(
                  key: const ValueKey('to-project'),
                  tooltip: l10n.back_to_project,
                  onPressed: busy ? null : controller.toProject,
                  icon: const Icon(Icons.arrow_back),
                )
              : IconButton(
                  tooltip: l10n.projects,
                  onPressed: busy ? null : controller.close,
                  icon: const Icon(Icons.close),
                ),
          title: Text(_projectTitle ?? l10n.projects),
          actions: [_gpu(), const SizedBox(width: 16)],
        ),
        body: body(),
      );
    }
    return Scaffold(
      appBar: AppBar(
        leading: sheet == null
            ? null
            : IconButton(
                key: const ValueKey('to-project'),
                tooltip: sheet.projectId != null
                    ? l10n.back_to_project
                    : l10n.projects,
                onPressed: busy
                    ? null
                    : sheet.projectId != null
                    ? controller.backToProject
                    : controller.close,
                icon: const Icon(Icons.arrow_back),
              ),
        title: Text(l10n.transcribe_title),
        actions: [
          _gpu(),
          const SizedBox(width: 8),
          IconButton(
            key: const ValueKey('open-lab'),
            tooltip: l10n.lab_tooltip,
            onPressed: busy ? null : () => context.pushRoute(LabRoute()),
            icon: const Icon(Icons.science_outlined),
          ),
          if (sheet != null)
            IconButton(
              tooltip: l10n.projects,
              onPressed: busy ? null : controller.close,
              icon: const Icon(Icons.home_outlined),
            ),
          Padding(
            padding: const .only(left: 4, right: 12),
            child: FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => controller.createProject(l10n.audio_files),
              icon: const Icon(Icons.library_music),
              label: Text(l10n.new_project),
            ),
          ),
        ],
      ),
      body: sheet == null ? body() : _sheetWorkspace(sheet, busy),
    );
  }

  /// The sheet as a page on a black desk, under its title and what it is
  /// (the transcription's name, the part of the recording).
  Widget _sheetDesk(SheetEntity sheet) {
    final dark = sheetScheme(context.colorScheme);
    final clip = sheet.clip;
    final ink = ScoreColors.of(context.colorScheme, const []).ink;
    final small = context.textTheme.bodySmall?.copyWith(
      color: dark.onSurfaceVariant,
    );
    return ColoredBox(
      key: const ValueKey('sheet-desk'),
      color: sheetDesk,
      child: ListView(
        padding: const .fromLTRB(32, 24, 32, 40),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: sheetOptions.horizontal
                    ? double.infinity
                    : sheetOptions.width.maxWidth,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: sheetPaper,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: dark.outlineVariant),
                ),
                child: Padding(
                  padding: const .fromLTRB(16, 32, 24, 32),
                  child: Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      // As on printed music: the title centered, what it
                      // is under it; the tempo on the left, the part of
                      // the recording on the right (where a composer goes).
                      Text(
                        sheet.title,
                        key: const ValueKey('sheet-title'),
                        textAlign: TextAlign.center,
                        style: context.textTheme.headlineMedium?.copyWith(
                          color: ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (sheet.name.isNotEmpty)
                        Padding(
                          padding: const .only(top: 4),
                          child: Text(
                            sheet.name,
                            textAlign: TextAlign.center,
                            style: context.textTheme.titleMedium?.copyWith(
                              color: dark.onSurfaceVariant,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            context.l10n.tempo_marking(
                              sheet.timing.bpm.round(),
                            ),
                            style: small,
                          ),
                          const Spacer(),
                          if (clip != null)
                            Text(
                              context.l10n.clip_range(
                                formatClipTime(clip.start),
                                formatClipTime(clip.end),
                                formatClipTime(clip.length),
                              ),
                              style: small,
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          sheetOptions,
                          _sheetHidden,
                        ]),
                        builder: (context, child) => ScoreViewComponent(
                          score: sheet.score,
                          timing: sheet.timing,
                          player: player.store,
                          onSeek: player.seek,
                          hiddenParts: _sheetHidden.value,
                          noteNames: sheetOptions.noteNames
                              ? context.l10n.note_letters.split(',')
                              : null,
                          staffSpace: baseStaffSpace * sheetOptions.zoom,
                          horizontal: sheetOptions.horizontal,
                          follow: sheetOptions.follow,
                          background: sheetPaper,
                          partOrder: [for (final p in sheet.parts) p.id],
                          allHiddenText: context.l10n.all_parts_muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Pixels between staff lines at 100% (big enough for crisp heads and
  /// symbols on a 1x screen).
  static const baseStaffSpace = 10.0;

  /// The side panel open next to the sheet (null: closed).
  _SheetPanel? _panel = _SheetPanel.instruments;

  /// View options on top; the icon rail and its panel on the left; the
  /// sheet; playback at the bottom.
  Widget _sheetWorkspace(SheetEntity sheet, bool busy) {
    final l10n = context.l10n;
    final history = sheet.history;
    final cleanup = history != null && sheetOptions.availableSteps.isNotEmpty;
    const panels = _SheetPanel.values;
    final open = panels.contains(_panel) ? _panel : null;
    final panel = switch (open) {
      null => null,
      _SheetPanel.instruments => ListenableBuilder(
        listenable: Listenable.merge([player.store, sheetOptions]),
        builder: (context, child) => MixerComponent(
          store: player.store,
          notes: {for (final p in sheet.parts) p.id: p.noteCount},
          hiddenParts: sheetOptions.hiddenParts,
          hideDisabled: sheetOptions.hideDisabled,
          onHideDisabled: (on) => sheetOptions.hideDisabled = on,
          hideMuted: sheetOptions.hideMuted,
          onHideMuted: (on) => sheetOptions.hideMuted = on,
          onShow: (track, shown) =>
              sheetOptions.setHidden(track.id, hidden: !shown),
          instruments: player.repository.instruments,
          partColors: ScoreColors.of(
            context.colorScheme,
            [for (final p in sheet.parts) p.id],
          ).parts,
          onSource: player.setSource,
          onVolume: player.setVolume,
          onInstrument: controller.setInstrument,
        ),
      ),
      _SheetPanel.cleanup => Column(
        crossAxisAlignment: .stretch,
        spacing: 16,
        children: [
          SheetPartsComponent(
            parts: sheet.parts,
            store: sheetOptions,
            enabled: !busy,
            onApply: controller.rescore,
          ),
          if (cleanup) ...[
            const Divider(height: 1),
            EditHistoryBarComponent(
              title: sheet.title,
              history: history,
              steps: sheetOptions.availableSteps,
              enabled: !busy,
              onStep: (id, value) => controller.runStep(id, value: value),
              onRestore: controller.restoreVersion,
              onUndo: controller.undo,
            ),
          ],
        ],
      ),
      _SheetPanel.info => SheetHeaderComponent(
        sheet: sheet,
        onOpenExternally: controller.listenExternally,
      ),
    };
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        SheetViewBarComponent(store: sheetOptions),
        const Divider(height: 1),
        Expanded(
          child: Row(
            crossAxisAlignment: .stretch,
            children: [
              NavigationRail(
                selectedIndex: open == null ? null : panels.indexOf(open),
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: (i) => setState(
                  () => _panel = panels[i] == open ? null : panels[i],
                ),
                destinations: [
                  for (final p in panels)
                    switch (p) {
                      _SheetPanel.instruments => NavigationRailDestination(
                        icon: const Icon(Icons.piano_outlined),
                        selectedIcon: const Icon(Icons.piano),
                        label: Text(l10n.panel_instruments),
                      ),
                      _SheetPanel.cleanup => NavigationRailDestination(
                        icon: const Icon(Icons.auto_fix_high_outlined),
                        selectedIcon: const Icon(Icons.auto_fix_high),
                        label: Text(l10n.panel_cleanup),
                      ),
                      _SheetPanel.info => NavigationRailDestination(
                        icon: const Icon(Icons.info_outline),
                        selectedIcon: const Icon(Icons.info),
                        label: Text(l10n.panel_info),
                      ),
                    },
                ],
              ),
              const VerticalDivider(width: 1),
              if (panel != null) ...[
                SizedBox(
                  key: ValueKey('panel-${open!.name}'),
                  width: 340,
                  child: ListView(
                    padding: const .all(16),
                    children: [panel],
                  ),
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(child: body()),
            ],
          ),
        ),
        const Divider(height: 1),
        playerPanel(sheet),
      ],
    );
  }

  Widget playerPanel(SheetEntity sheet) {
    return ListenableBuilder(
      listenable: player.store,
      builder: (context, child) {
        final failure = player.store.failure;
        return Column(
          crossAxisAlignment: .stretch,
          children: [
            PlayerPanelComponent(
              store: player.store,
              timing: sheet.timing,
              onTogglePlay: player.togglePlay,
              onStop: player.stop,
              onSkip: player.skip,
              onSeek: player.seek,
              onSpeed: player.setSpeed,
            ),
            if (failure != null)
              Padding(
                padding: const .fromLTRB(16, 0, 16, 8),
                child: Text(
                  context.l10n.playback_failed(failure.toString()),
                  style: TextStyle(color: context.colorScheme.error),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget body() {
    return switch (store.state) {
      TranscribeIdleState() => TranscribeWelcomeComponent(library: library()),
      final TranscribeTranscribingState state => ListenableBuilder(
        listenable: statusStore,
        builder: (context, child) => TranscribeProgressComponent(
          title: state.title,
          options: state.options,
          status: statusStore.status,
          onCancel: controller.cancelWork,
          cancelling: controller.store.cancelling,
        ),
      ),
      TranscribeOpeningState(:final title) => ListenableBuilder(
        listenable: statusStore,
        builder: (context, child) => TranscribeProgressComponent(
          title: title,
          opening: true,
          status: statusStore.status,
        ),
      ),
      TranscribeProjectState(:final choice) => ProjectComponent(
        project: choice.project,
        selected: choice.clip,
        actions: _projectActions,
        waveform: ListenableBuilder(
          listenable: player.store,
          builder: (context, child) => RecordingClipComponent(
            // A clip picked from the list replaces the selection.
            key: ValueKey(
              '${choice.project.id}-${choice.clip.start}-${choice.clip.end}',
            ),
            recording: choice.recording,
            initial: choice.clip,
            player: player.store,
            onTogglePlay: player.togglePlay,
            onStop: player.stop,
            onSkip: player.skip,
            onSeek: player.seek,
            onPlayClip: (clip) => player.playRange(clip.start, clip.end),
            onAnalyze: controller.prepareAnalysis,
            onTranscribeRaw: controller.prepareRaw,
            onChooseInstruments: controller.prepareManual,
          ),
        ),
      ),
      TranscribeDetectingState(:final title) => ListenableBuilder(
        listenable: statusStore,
        builder: (context, child) => TranscribeProgressComponent(
          title: title,
          detecting: true,
          status: statusStore.status,
          onCancel: controller.cancelWork,
          cancelling: controller.store.cancelling,
        ),
      ),
      final TranscribeChoosingState state => ListenableBuilder(
        listenable: statusStore,
        builder: (context, child) => ClipAnalysisComponent(
          key: ValueKey(state.detection.id),
          detection: state.detection,
          recording: state.choice.recording,
          clip: state.choice.clip,
          player: player.store,
          onPlay: () => player.playRange(
            state.choice.clip.start,
            state.choice.clip.end,
          ),
          onPause: player.pause,
          onSeek: player.seek,
          separation: state.separation,
          initial: state.initial,
          fast: controller.optionsStore.fast,
          status: statusStore.status,
          onTranscribe: controller.prepareChosen,
          onBack: controller.backToClip,
          onCancel: controller.backToClip,
        ),
      ),
      TranscribeAnalyzeSetupState(:final choice, :final previous) =>
        AnalyzeSetupComponent(
          clip: choice.clip,
          previous: previous,
          options: controller.optionsStore,
          onStart: controller.startSetup,
          onUse: controller.openAnalysis,
          onBack: controller.backToClip,
        ),
      final TranscribeSetupState state => TranscribeSetupComponent(
        key: ValueKey(state),
        state: state,
        options: controller.optionsStore,
        onStart: controller.startSetup,
        onBack: controller.backToClip,
      ),
      TranscribeLoadingSheetState() => const TranscribeProgressComponent(),
      TranscribeFailureState(:final failure) => TranscribeFailureComponent(
        failure: failure,
      ),
      TranscribeReadyState(:final sheet) => _sheetDesk(sheet),
    };
  }
}

/// The panels the sheet's icon rail opens.
enum _SheetPanel { instruments, cleanup, info }

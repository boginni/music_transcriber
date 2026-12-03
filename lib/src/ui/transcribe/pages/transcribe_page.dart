import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../app/extensions/context_extensions.dart';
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
import '../controllers/player_store.dart';
import '../controllers/server_status_store.dart';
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

  /// Parts muted in the mixer: left off the sheet.
  final _hiddenParts = ValueNotifier<Set<String>>(const {});

  @override
  void initState() {
    super.initState();
    player.store.addListener(_updateHiddenParts);
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      init();
    });
  }

  void _updateHiddenParts() {
    final hidden = {
      for (final t in player.store.tracks)
        if (t.hasSynth && t.source == TrackSource.off) t.id,
    };
    if (!setEquals(hidden, _hiddenParts.value)) {
      _hiddenParts.value = hidden;
    }
  }

  Future<void> init() async {
    await controller.init();
  }

  @override
  void dispose() {
    player.store.removeListener(_updateHiddenParts);
    _hiddenParts.dispose();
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
        title: Text(
          sheet == null
              ? l10n.transcribe_title
              : sheet.name.isEmpty
              ? sheet.title
              : '${sheet.title} — ${sheet.name}',
        ),
        actions: [
          _gpu(),
          const SizedBox(width: 8),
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

  /// The side panel open next to the sheet (null: closed).
  _SheetPanel? _panel = _SheetPanel.instruments;

  /// View options on top; the icon rail and its panel on the left; the
  /// sheet; playback at the bottom.
  Widget _sheetWorkspace(SheetEntity sheet, bool busy) {
    final l10n = context.l10n;
    final history = sheet.history;
    final cleanup = history != null && sheetOptions.availableSteps.isNotEmpty;
    final panels = [
      _SheetPanel.instruments,
      if (cleanup) _SheetPanel.cleanup,
      _SheetPanel.info,
    ];
    final open = panels.contains(_panel) ? _panel : null;
    final panel = switch (open) {
      null => null,
      _SheetPanel.instruments => Column(
        crossAxisAlignment: .stretch,
        spacing: 16,
        children: [
          SheetPartsComponent(
            parts: sheet.parts,
            store: sheetOptions,
            enabled: !busy,
            onApply: controller.rescore,
          ),
          const Divider(height: 1),
          ListenableBuilder(
            listenable: player.store,
            builder: (context, child) => MixerComponent(
              store: player.store,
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
        ],
      ),
      _SheetPanel.cleanup => EditHistoryBarComponent(
        title: sheet.title,
        history: history!,
        steps: sheetOptions.availableSteps,
        enabled: !busy,
        onStep: controller.runStep,
        onRestore: controller.restoreVersion,
        onUndo: controller.undo,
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
      TranscribeReadyState(:final sheet) => ListView(
        padding: const .all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: sheetOptions.horizontal
                    ? double.infinity
                    : sheetOptions.width.maxWidth,
              ),
              child: Card.filled(
                margin: .zero,
                color: context.colorScheme.surfaceContainerLow,
                child: Padding(
                  padding: const .fromLTRB(16, 24, 24, 24),
                  child: ValueListenableBuilder(
                    valueListenable: _hiddenParts,
                    builder: (context, hidden, child) => ScoreViewComponent(
                      score: sheet.score,
                      timing: sheet.timing,
                      player: player.store,
                      onSeek: player.seek,
                      hiddenParts: hidden,
                      noteNames: sheetOptions.noteNames
                          ? context.l10n.note_letters.split(',')
                          : null,
                      staffSpace: 8 * sheetOptions.zoom,
                      horizontal: sheetOptions.horizontal,
                      background: context.colorScheme.surfaceContainerLow,
                      partOrder: [for (final p in sheet.parts) p.id],
                      allHiddenText: context.l10n.all_parts_muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    };
  }
}

/// The panels the sheet's icon rail opens.
enum _SheetPanel { instruments, cleanup, info }

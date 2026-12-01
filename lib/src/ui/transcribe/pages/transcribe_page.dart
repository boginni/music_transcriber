import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../components/edit_history_bar_component.dart';
import '../components/gpu_status_component.dart';
import '../components/clip_analysis_component.dart';
import '../components/library_list_component.dart';
import '../components/player_panel_component.dart';
import '../components/recording_clip_component.dart';
import '../components/score/score_colors.dart';
import '../components/score/score_view_component.dart';
import '../components/sheet_header_component.dart';
import '../components/sheet_options_bar_component.dart';
import '../components/transcribe_failure_component.dart';
import '../components/transcribe_options_bar_component.dart';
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

/// Pick a recording, have the local server transcribe it, then read and
/// play the sheet music (drawn and synthesized by the app).
class TranscribePage extends StatefulWidget {
  const TranscribePage({super.key, required this.controller});

  final TranscribeController controller;

  @override
  State<TranscribePage> createState() => _TranscribePageState();
}

class _TranscribePageState extends State<TranscribePage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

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

  void onOpen(String jobId) {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    controller.open(jobId);
  }

  Future<void> onDelete(TranscriptionJobEntity job) async {
    if (await confirmDeleteJob(context, job)) {
      await controller.delete(job.id);
    }
  }

  Widget library() {
    return ValueListenableBuilder(
      valueListenable: libraryStore,
      builder: (context, state, child) => LibraryListComponent(
        state: state,
        currentId: store.sheet?.id,
        onOpen: onOpen,
        onDelete: onDelete,
        onRetry: controller.libraryController.load,
      ),
    );
  }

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

  /// Picking the part, analyzing, choosing, transcribing: their own page.
  bool get _inNewTranscription => switch (store.state) {
    TranscribeOpeningState() ||
    TranscribeClippingState() ||
    TranscribeDetectingState() ||
    TranscribeChoosingState() ||
    TranscribeTranscribingState() => true,
    _ => false,
  };

  Widget _gpu() => ListenableBuilder(
    listenable: statusStore,
    builder: (context, child) => GpuStatusComponent(
      status: statusStore.status,
      onFree: controller.statusController.freeGpu,
    ),
  );

  Widget _scaffold(BuildContext context, SheetEntity? sheet, bool busy) {
    final l10n = context.l10n;
    if (_inNewTranscription) {
      return Scaffold(
        key: const ValueKey('new-transcription'),
        appBar: AppBar(
          leading: IconButton(
            tooltip: l10n.cancel,
            onPressed: busy ? null : controller.cancel,
            icon: const Icon(Icons.close),
          ),
          title: Text(l10n.new_transcription),
          actions: [_gpu(), const SizedBox(width: 16)],
        ),
        body: Column(
          crossAxisAlignment: .stretch,
          children: [
            TranscribeOptionsBarComponent(
              store: controller.optionsStore,
              enabled: !busy,
            ),
            const Divider(height: 1),
            Expanded(child: body()),
          ],
        ),
      );
    }
    final history = sheet?.history;
    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        width: 420,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              Padding(
                padding: const .all(16),
                child: Text(
                  l10n.saved_scores,
                  style: context.textTheme.titleLarge,
                ),
              ),
              Expanded(child: library()),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: Text(l10n.transcribe_title),
        actions: [
          _gpu(),
          const SizedBox(width: 16),
          if (controller.canTranscribeAgain)
            Padding(
              padding: const .only(right: 8),
              child: OutlinedButton.icon(
                onPressed: busy ? null : controller.transcribeAgain,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.transcribe_again),
              ),
            ),
          Padding(
            padding: const .only(right: 12),
            child: FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => controller.pickRecording(l10n.audio_files),
              icon: const Icon(Icons.library_music),
              label: Text(l10n.new_transcription),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: .stretch,
        children: [
          if (sheet != null) ...[
            SheetOptionsBarComponent(
              parts: sheet.parts,
              store: controller.sheetOptionsStore,
              enabled: !busy,
              onApply: controller.rescore,
            ),
            if (history != null &&
                controller.sheetOptionsStore.availableSteps.isNotEmpty) ...[
              const Divider(height: 1),
              EditHistoryBarComponent(
                title: sheet.title,
                history: history,
                steps: controller.sheetOptionsStore.availableSteps,
                enabled: !busy,
                onStep: controller.runStep,
                onRestore: controller.restoreVersion,
                onUndo: controller.undo,
              ),
            ],
            const Divider(height: 1),
            playerPanel(sheet),
            const Divider(height: 1),
          ],
          Expanded(child: body()),
        ],
      ),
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
              instruments: player.repository.instruments,
              onTogglePlay: player.togglePlay,
              onStop: player.stop,
              onSkip: player.skip,
              onSeek: player.seek,
              onSpeed: player.setSpeed,
              partColors: ScoreColors.of(
                context.colorScheme,
                [for (final p in sheet.parts) p.id],
              ).parts,
              onSource: player.setSource,
              onVolume: player.setVolume,
              onInstrument: controller.setInstrument,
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
      TranscribeClippingState(:final choice) => ListenableBuilder(
        listenable: Listenable.merge([player.store, controller.optionsStore]),
        builder: (context, child) => RecordingClipComponent(
          key: ValueKey(choice.recording.id),
          recording: choice.recording,
          initial: choice.clip,
          player: player.store,
          onTogglePlay: player.togglePlay,
          onStop: player.stop,
          onSkip: player.skip,
          onSeek: player.seek,
          onPlayClip: (clip) => player.playRange(clip.start, clip.end),
          onAnalyze: controller.analyzeClip,
          onTranscribeRaw: controller.transcribeRaw,
          onCancel: controller.cancel,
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
          onTranscribe: controller.transcribeChosen,
          onBack: controller.backToClip,
          onCancel: controller.cancel,
        ),
      ),
      TranscribeLoadingSheetState() => const TranscribeProgressComponent(),
      TranscribeFailureState(:final failure) => TranscribeFailureComponent(
        failure: failure,
      ),
      TranscribeReadyState(:final sheet) => ListView(
        padding: const .all(16),
        children: [
          SheetHeaderComponent(
            sheet: sheet,
            onOpenExternally: controller.listenExternally,
          ),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: sheetOptions.horizontal ? double.infinity : 1100,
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

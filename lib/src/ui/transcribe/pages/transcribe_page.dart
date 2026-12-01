import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../components/gpu_status_component.dart';
import '../components/instrument_choice_component.dart';
import '../components/library_list_component.dart';
import '../components/player_panel_component.dart';
import '../components/score/score_view_component.dart';
import '../components/sheet_header_component.dart';
import '../components/sheet_options_bar_component.dart';
import '../components/transcribe_failure_component.dart';
import '../components/transcribe_options_bar_component.dart';
import '../components/transcribe_progress_component.dart';
import '../components/transcribe_welcome_component.dart';
import '../controllers/library_store.dart';
import '../controllers/player_controller.dart';
import '../controllers/server_status_store.dart';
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
                      context.l10n.saved_scores,
                      style: context.textTheme.titleLarge,
                    ),
                  ),
                  Expanded(child: library()),
                ],
              ),
            ),
          ),
          appBar: AppBar(
            title: Text(context.l10n.transcribe_title),
            actions: [
              ListenableBuilder(
                listenable: statusStore,
                builder: (context, child) =>
                    GpuStatusComponent(status: statusStore.status),
              ),
              const SizedBox(width: 16),
              Padding(
                padding: const .only(right: 12),
                child: FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => controller.pickAndTranscribe(
                          context.l10n.audio_files,
                        ),
                  icon: const Icon(Icons.library_music),
                  label: Text(context.l10n.pick_audio_file),
                ),
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: .stretch,
            children: [
              TranscribeOptionsBarComponent(
                store: controller.optionsStore,
                enabled: !busy,
                canTranscribeAgain: controller.canTranscribeAgain,
                onTranscribeAgain: controller.transcribeAgain,
              ),
              if (sheet != null) ...[
                const Divider(height: 1),
                SheetOptionsBarComponent(
                  parts: sheet.parts,
                  store: controller.sheetOptionsStore,
                  enabled: !busy,
                  onApply: controller.rescore,
                ),
                const Divider(height: 1),
                playerPanel(sheet),
              ],
              const Divider(height: 1),
              Expanded(child: body()),
            ],
          ),
        );
      },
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
              onSeek: player.seek,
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
        ),
      ),
      TranscribeDetectingState(:final title) => ListenableBuilder(
        listenable: statusStore,
        builder: (context, child) => TranscribeProgressComponent(
          title: title,
          detecting: true,
          status: statusStore.status,
        ),
      ),
      final TranscribeChoosingState state => ListenableBuilder(
        listenable: statusStore,
        builder: (context, child) => InstrumentChoiceComponent(
          key: ValueKey(state.detection.id),
          detection: state.detection,
          initial: state.initial,
          fast: controller.optionsStore.fast,
          status: statusStore.status,
          onTranscribe: controller.transcribeChosen,
          onCancel: controller.cancelChoice,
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
              constraints: const BoxConstraints(maxWidth: 1100),
              // Paper: sheet music stays black on white in dark mode too.
              child: Material(
                color: Colors.white,
                elevation: 2,
                child: Padding(
                  padding: const .fromLTRB(16, 24, 24, 24),
                  child: ScoreViewComponent(
                    score: sheet.score,
                    timing: sheet.timing,
                    player: player.store,
                    onSeek: player.seek,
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

import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/repositories/device_runtime_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import 'library_controller.dart';
import 'player_controller.dart';
import 'player_store.dart';
import 'sheet_options_store.dart';
import 'transcribe_options_store.dart';
import 'transcribe_store.dart';

/// Recording -> sheet music: transcribing, reopening saved ones, choosing
/// what goes on the sheet. Playback and the library have their own
/// controllers.
class TranscribeController {
  final TranscribeStore store;
  final TranscribeOptionsStore optionsStore;
  final SheetOptionsStore sheetOptionsStore;
  final LibraryController libraryController;
  final PlayerController playerController;
  final TranscriptionRepository repository;
  final DeviceRuntimeRepository runtimeRepository;

  const TranscribeController(
    this.repository,
    this.runtimeRepository, {
    required this.store,
    required this.optionsStore,
    required this.sheetOptionsStore,
    required this.libraryController,
    required this.playerController,
  });

  static const audioExtensions = ['mp3', 'wav', 'flac', 'ogg', 'm4a'];

  Future<void> init() async {
    await Future.wait([libraryController.init(), loadInstrumentHints()]);
  }

  /// Without them (server not up yet) the hints picker just stays hidden.
  Future<void> loadInstrumentHints() async {
    final result = await repository.getInstrumentHints();
    if (result.isSuccess) {
      optionsStore.availableHints = result.success;
    }
  }

  /// Picks a recording and transcribes it; [label] names the file type.
  Future<void> pickAndTranscribe(String label) async {
    final picked = await runtimeRepository.pickFile(
      label: label,
      extensions: audioExtensions,
    );
    if (picked.isFailure) {
      store.state = TranscribeState.failure(picked.failure);
      picked.failure.throwError();
    }
    final file = picked.success;
    if (file == null) {
      return;
    }
    optionsStore.file = file;

    final options = optionsStore.options(simplify: sheetOptionsStore.simplify);
    await _transcribe(
      file.name,
      options,
      () => repository.transcribeFile(
        TranscribeFileParamsEntity(file: file, options: options),
      ),
    );
  }

  /// Transcribes the shown job's recording again with the current options
  /// (no re-upload), or else the last picked file.
  Future<void> transcribeAgain() async {
    final options = optionsStore.options(simplify: sheetOptionsStore.simplify);
    final sheet = store.sheet;
    final file = optionsStore.file;
    if (sheet != null) {
      await _transcribe(
        sheet.title,
        options,
        () => repository.transcribeAgain(
          TranscribeAgainParamsEntity(jobId: sheet.id, options: options),
        ),
      );
    } else if (file != null) {
      await _transcribe(
        file.name,
        options,
        () => repository.transcribeFile(
          TranscribeFileParamsEntity(file: file, options: options),
        ),
      );
    }
  }

  bool get canTranscribeAgain =>
      store.sheet != null || optionsStore.file != null;

  Future<void> _transcribe(
    String title,
    TranscriptionOptionsEntity options,
    Future<Result<SheetEntity>> Function() run,
  ) async {
    playerController.pause();
    store.state = TranscribeState.transcribing(title, options);
    final result = await run();
    if (result.isSuccess) {
      unawaited(libraryController.load()); // it's in the library now
    }
    _showResult(result);
  }

  /// Reopens a saved transcription (no AI: instant).
  Future<void> open(String jobId) async {
    playerController.pause();
    store.state = TranscribeState.loadingSheet();
    _showResult(await repository.openJob(jobId));
  }

  /// Rebuilds the sheet with the chosen parts / simplify (no AI: seconds),
  /// playing on from the same spot.
  Future<void> rescore() async {
    final sheet = store.sheet;
    final parts = sheetOptionsStore.orderedSelection;
    if (sheet == null || parts.isEmpty) {
      return;
    }
    final position = playerController.store.position;
    playerController.pause();
    store.state = TranscribeState.loadingSheet();
    _showResult(
      await repository.rescore(
        RescoreParamsEntity(
          jobId: sheet.id,
          partIds: parts,
          simplify: sheetOptionsStore.simplify,
        ),
      ),
      position: position,
    );
  }

  void _showResult(Result<SheetEntity> result, {Duration? position}) {
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    final sheet = result.success;
    sheetOptionsStore.reset(sheet);
    store.state = TranscribeState.ready(sheet);
    unawaited(playerController.load(sheet, position: position));
  }

  /// Deletes a saved transcription; closes it if it is the one shown.
  Future<void> delete(String jobId) async {
    if (store.sheet?.id == jobId) {
      playerController.pause();
      store.state = TranscribeState.idle();
    }
    await libraryController.delete(jobId);
  }

  /// Plays a part with another instrument; the server remembers the choice
  /// for when the job is reopened.
  Future<void> setInstrument(MixTrack track, int program) async {
    final sheet = store.sheet;
    if (sheet != null) {
      unawaited(
        repository.setInstrument(
          SetInstrumentParamsEntity(
            jobId: sheet.id,
            partId: track.id,
            program: program,
          ),
        ),
      );
    }
    await playerController.setProgram(track, program);
  }

  /// Opens a recording (e.g. a skipped part) in the system's player.
  Future<void> listenExternally(String url) async {
    final result = await runtimeRepository.openExternally(url);
    if (result.isFailure) {
      result.failure.throwError();
    }
  }

  void dispose() => playerController.dispose();
}

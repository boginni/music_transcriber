import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../player/controllers/player_controller.dart';
import 'instruments_store.dart';

class InstrumentsController {
  final TranscriptionRepository repository;
  final InstrumentsStore store;
  final PlayerController playerController;
  final String? projectId;
  final ClipEntity? range;
  final String? analysisId;

  const InstrumentsController(
    this.repository, {
    required this.store,
    required this.playerController,
    required this.projectId,
    required this.range,
    required this.analysisId,
  });

  Future<void> init() async {
    final projectId = this.projectId;
    if (projectId == null || (range == null && analysisId == null)) {
      store.state = InstrumentsStoreState.invalidParams();
      return;
    }

    final project = await repository.getProject(projectId);

    if (project.isFailure) {
      store.state = InstrumentsStoreState.failure(project.failure);
      project.failure.throwError();
    }

    final presets = await repository.getInstrumentHints();

    if (presets.isFailure) {
      store.state = InstrumentsStoreState.failure(presets.failure);
      presets.failure.throwError();
    }

    final detection = await _detection(project.success, presets.success);

    if (detection.isFailure) {
      store.state = InstrumentsStoreState.failure(detection.failure);
      detection.failure.throwError();
    }

    final found = detection.success;
    final clip = range ?? project.success.clip(found.clipId);
    if (clip == null) {
      store.state = InstrumentsStoreState.invalidParams();
      return;
    }

    store.state = InstrumentsStoreState.success(
      project: project.success,
      range: clip,
      detection: found,
      separation: SeparationMode.instruments,
      chosen: found.manual
          ? const {}
          : found.recommended?.instruments.toSet() ?? found.suggested,
      presets: presets.success,
    );
    await playerController.loadRecording(project.success.url);
  }

  void dispose() => playerController.dispose();

  Future<Result<InstrumentDetectionEntity>> _detection(
    ProjectEntity project,
    List<InstrumentHintEntity> presets,
  ) async {
    if (analysisId case final analysisId?) {
      return repository.getAnalysis(project.id, analysisId);
    }
    return Result.success(
      InstrumentDetectionEntity(
        id: '',
        title: project.title,
        duration: range?.length ?? Duration.zero,
        instruments: [
          for (final h in presets)
            DetectedInstrumentEntity(id: h.id, name: h.name, share: 0),
        ],
        estimate: const TranscriptionEstimateEntity(
          fixed: Duration.zero,
          isolate: Duration.zero,
          transcribe: Duration.zero,
          transcribeFast: Duration.zero,
        ),
      ),
    );
  }

  void choose(String id, {required bool chosen}) {
    _update(
      (s) => s.copyWith(
        chosen: chosen ? {...s.chosen, id} : ({...s.chosen}..remove(id)),
      ),
    );
  }

  void setSeparation(SeparationMode separation) {
    _update((s) => s.copyWith(separation: separation));
  }

  void setDraftName(String name) => _update((s) => s.copyWith(draftName: name));

  void setDraftPrompt(String prompt) =>
      _update((s) => s.copyWith(draftPrompt: prompt));

  void setDraftLabel(String? label) =>
      _update((s) => s.copyWith(draftLabel: () => label));

  void addOwnPart() {
    _update((s) {
      if (!s.canAddOwn) {
        return s;
      }
      final prompt = s.draftPrompt.trim();
      final name = s.draftName.trim().isEmpty ? prompt : s.draftName.trim();
      final part = PartRequestEntity(
        id: PartRequestEntity.idFor(name, [
          for (final p in s.presets) p.id,
          for (final i in s.detection.instruments) i.id,
          for (final p in s.own) p.id,
        ]),
        name: name,
        prompt: prompt,
        label: s.draftLabel,
      );
      return s.copyWith(
        own: [...s.own, part],
        draftName: '',
        draftPrompt: '',
        draftLabel: () => null,
      );
    });
  }

  void removeOwnPart(String id) {
    _update(
      (s) => s.copyWith(
        own: [
          for (final p in s.own)
            if (p.id != id) p,
        ],
      ),
    );
  }

  void setFilter(String filter) {
    _update((s) => s.copyWith(filter: filter));
  }

  void pause() => playerController.pause();

  Future<void> playPreview() async {
    final state = store.state;
    if (state is InstrumentsStoreSuccessState) {
      await playerController.playRange(state.range.start, state.range.end);
    }
  }

  void _update(
    InstrumentsStoreSuccessState Function(InstrumentsStoreSuccessState s)
    change,
  ) {
    final state = store.state;
    if (state is InstrumentsStoreSuccessState) {
      store.state = change(state);
    }
  }
}

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import '../../../domain/failures/route_failures.dart';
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

    final isMissingClip = range == null && analysisId == null;

    if (projectId == null || isMissingClip) {
      store.state = InstrumentsStoreState.failure(
        const InvalidRouteParamsFailure(),
      );
      return;
    }

    store.state = InstrumentsStoreState.loading();

    final projectResult = await repository.getProject(projectId);

    if (projectResult.isFailure) {
      store.state = InstrumentsStoreState.failure(projectResult.failure);
      projectResult.failure.throwError();
    }

    final presetsResult = await repository.getInstrumentHints();

    if (presetsResult.isFailure) {
      store.state = InstrumentsStoreState.failure(presetsResult.failure);
      presetsResult.failure.throwError();
    }

    final detectionResult = await _loadDetection(
      projectResult.success,
      presetsResult.success,
    );

    if (detectionResult.isFailure) {
      store.state = InstrumentsStoreState.failure(detectionResult.failure);
      detectionResult.failure.throwError();
    }

    final foundInstruments = detectionResult.success;
    final clip = range ?? projectResult.success.clip(foundInstruments.clipId);

    if (clip == null) {
      store.state = InstrumentsStoreState.failure(
        const InvalidRouteParamsFailure(),
      );
      return;
    }

    store.state = InstrumentsStoreState.success(
      project: projectResult.success,
      range: clip,
      detection: foundInstruments,
      separation: SeparationModeEnum.instruments,
      chosen: foundInstruments.manual
          ? const {}
          : foundInstruments.recommended?.instruments.toSet() ??
                foundInstruments.suggested,
      presets: presetsResult.success,
    );
    await playerController.loadRecording(projectResult.success.url);
  }

  void dispose() {
    playerController.dispose();
    store.dispose();
  }

  Future<Result<InstrumentDetectionEntity>> _loadDetection(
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
          for (final hint in presets)
            DetectedInstrumentEntity(id: hint.id, name: hint.name, share: 0),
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

  void choose(String id, {required bool isChosen}) {
    _updateSuccess(
      (s) => s.copyWith(
        chosen: isChosen ? {...s.chosen, id} : ({...s.chosen}..remove(id)),
      ),
    );
  }

  void setSeparation(SeparationModeEnum separation) {
    _updateSuccess((s) => s.copyWith(separation: separation));
  }

  void setDraftLabel(String? label) =>
      _updateSuccess((s) => s.copyWith(draftLabel: () => label));

  void addOwnPart() {
    if (store.canAddOwn == false) {
      return;
    }

    final prompt = store.ownPrompt.text.trim();
    final typedName = store.ownName.text.trim();
    final name = typedName.isEmpty ? prompt : typedName;

    _updateSuccess(
      (s) => s.copyWith(
        own: [
          ...s.own,
          PartRequestEntity(
            id: PartRequestEntity.idFor(name, [
              for (final part in s.presets) part.id,
              for (final instrument in s.detection.instruments) instrument.id,
              for (final part in s.own) part.id,
            ]),
            name: name,
            prompt: prompt,
            label: s.draftLabel,
          ),
        ],
        draftLabel: () => null,
      ),
    );
    store.ownName.clear();
    store.ownPrompt.clear();
  }

  void removeOwnPart(String id) {
    _updateSuccess(
      (s) => s.copyWith(
        own: s.own.where((part) => part.id != id).toList(),
      ),
    );
  }

  void pause() => playerController.pause();

  Future<void> playPreview() async {
    final state = store.state;

    if (state is InstrumentsStoreSuccessState) {
      await playerController.playRange(state.range.start, state.range.end);
    }
  }

  void _updateSuccess(
    InstrumentsStoreSuccessState Function(InstrumentsStoreSuccessState s)
    change,
  ) {
    final state = store.state;

    if (state is InstrumentsStoreSuccessState) {
      store.state = change(state);
    }
  }
}

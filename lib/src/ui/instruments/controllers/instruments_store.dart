import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';

class InstrumentsStore extends ChangeNotifier
    implements ValueListenable<InstrumentsStoreState> {
  InstrumentsStoreState _state = InstrumentsStoreState.loading();

  InstrumentsStoreState get state => _state;

  set state(InstrumentsStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  InstrumentsStoreState get value => _state;
}

sealed class InstrumentsStoreState {
  const InstrumentsStoreState();

  factory InstrumentsStoreState.loading() = InstrumentsStoreLoadingState;

  factory InstrumentsStoreState.invalidParams() =
      InstrumentsStoreInvalidParamsState;

  factory InstrumentsStoreState.failure(Failure failure) =
      InstrumentsStoreFailureState;

  factory InstrumentsStoreState.success({
    required ProjectEntity project,
    required ClipEntity range,
    required InstrumentDetectionEntity detection,
    required SeparationMode separation,
    required Set<String> chosen,
    required List<InstrumentHintEntity> presets,
    String filter,
  }) = InstrumentsStoreSuccessState;
}

class InstrumentsStoreLoadingState extends InstrumentsStoreState {
  const InstrumentsStoreLoadingState();
}

class InstrumentsStoreInvalidParamsState extends InstrumentsStoreState {
  const InstrumentsStoreInvalidParamsState();
}

class InstrumentsStoreFailureState extends InstrumentsStoreState {
  const InstrumentsStoreFailureState(this.failure);

  final Failure failure;
}

class InstrumentsStoreSuccessState extends InstrumentsStoreState {
  const InstrumentsStoreSuccessState({
    required this.project,
    required this.range,
    required this.detection,
    required this.separation,
    required this.chosen,
    required this.presets,
    this.filter = '',
    this.own = const [],
    this.draftName = '',
    this.draftPrompt = '',
    this.draftLabel,
  });

  final ProjectEntity project;
  final ClipEntity range;
  final InstrumentDetectionEntity detection;
  final SeparationMode separation;
  final Set<String> chosen;
  final String filter;

  // Every instrument MuScriptor knows (and drums): what an own part can be
  // transcribed as.
  final List<InstrumentHintEntity> presets;

  // Parts described by the user, isolated beside the chosen ones.
  final List<PartRequestEntity> own;
  final String draftName;
  final String draftPrompt;
  final String? draftLabel;

  bool get isolating => separation == SeparationMode.instruments;

  // Drums are isolated for playback only, so they matter only when
  // isolating.
  Set<String> get sent =>
      isolating ? chosen : chosen.where((id) => id != 'drums').toSet();

  List<PartRequestEntity> get sentOwn => isolating ? own : const [];

  bool get canContinue =>
      !isolating || chosen.any((id) => id != 'drums') || own.isNotEmpty;

  bool get canAddOwn => draftPrompt.trim().isNotEmpty;

  List<InstrumentHintEntity> get labels => [
    for (final p in presets)
      if (p.id != 'drums') p,
  ];

  List<String> get sentInDetectionOrder {
    final detected = [
      for (final i in detection.instruments)
        if (sent.contains(i.id)) i.id,
    ];
    return [
      ...detected,
      ...sent.where((id) => !detected.contains(id)),
      for (final p in sentOwn) p.id,
    ];
  }

  List<DetectedInstrumentEntity> get listed {
    final query = filter.trim().toLowerCase();
    return [
      for (final i in detection.instruments)
        if (query.isEmpty ||
            chosen.contains(i.id) ||
            i.name.toLowerCase().contains(query))
          i,
    ];
  }

  Duration get estimate => detection.estimate.forMode(separation, {
    ...sent,
    for (final p in sentOwn) p.id,
  }, fast: false);

  InstrumentsStoreSuccessState copyWith({
    SeparationMode? separation,
    Set<String>? chosen,
    String? filter,
    List<PartRequestEntity>? own,
    String? draftName,
    String? draftPrompt,
    String? Function()? draftLabel,
  }) {
    return InstrumentsStoreSuccessState(
      project: project,
      range: range,
      detection: detection,
      presets: presets,
      separation: separation ?? this.separation,
      chosen: chosen ?? this.chosen,
      filter: filter ?? this.filter,
      own: own ?? this.own,
      draftName: draftName ?? this.draftName,
      draftPrompt: draftPrompt ?? this.draftPrompt,
      draftLabel: draftLabel == null ? this.draftLabel : draftLabel(),
    );
  }
}

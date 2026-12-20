import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/label_mode_enum.dart';
import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/muscriptor_size_enum.dart';
import '../../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import '../../../domain/dto/entities/transcription/transcription_engine_enum.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';

class TranscriptionSetupStore extends ChangeNotifier
    implements ValueListenable<TranscriptionSetupStoreState> {
  TranscriptionSetupStoreState _state = TranscriptionSetupStoreState.initial();

  TranscriptionSetupStoreState get state => _state;

  set state(TranscriptionSetupStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  TranscriptionSetupStoreState get value => _state;
}

sealed class TranscriptionSetupStoreState {
  const TranscriptionSetupStoreState();

  factory TranscriptionSetupStoreState.initial() =
      TranscriptionSetupStoreInitialState;

  factory TranscriptionSetupStoreState.loading() =
      TranscriptionSetupStoreLoadingState;

  factory TranscriptionSetupStoreState.failure(Failure failure) =
      TranscriptionSetupStoreFailureState;

  factory TranscriptionSetupStoreState.setup({
    required ProjectEntity project,
    required ClipEntity range,
    required SeparationModeEnum separation,
    required List<DetectedInstrumentEntity> instruments,
    required String? analysisId,
    List<PartRequestEntity> ownParts,
  }) = TranscriptionSetupStoreSetupState;

  factory TranscriptionSetupStoreState.transcribing(
    TranscriptionSetupStoreSetupState setup, {
    bool cancelling,
  }) = TranscriptionSetupStoreTranscribingState;

  factory TranscriptionSetupStoreState.busy(
    TranscriptionSetupStoreSetupState setup, {
    required String task,
    bool cancelling,
  }) = TranscriptionSetupStoreBusyState;
}

class TranscriptionSetupStoreInitialState extends TranscriptionSetupStoreState {
  const TranscriptionSetupStoreInitialState();
}

class TranscriptionSetupStoreLoadingState extends TranscriptionSetupStoreState {
  const TranscriptionSetupStoreLoadingState();
}

class TranscriptionSetupStoreFailureState extends TranscriptionSetupStoreState {
  const TranscriptionSetupStoreFailureState(this.failure);

  final Failure failure;
}

sealed class TranscriptionSetupStoreSuccessState
    extends TranscriptionSetupStoreState {
  const TranscriptionSetupStoreSuccessState();
}

class TranscriptionSetupStoreSetupState
    extends TranscriptionSetupStoreSuccessState {
  const TranscriptionSetupStoreSetupState({
    required this.project,
    required this.range,
    required this.separation,
    required this.instruments,
    required this.analysisId,
    this.ownParts = const [],
    this.engine = TranscriptionEngineEnum.muscriptor,
    this.muscriptor = MuscriptorSizeEnum.large,
    this.isolator = ModelSizeEnum.large,
    this.fast = false,
    this.defaultLabels = LabelModeEnum.all,
    this.labels = const {},
  });

  final ProjectEntity project;
  final ClipEntity range;
  final SeparationModeEnum separation;
  final List<DetectedInstrumentEntity> instruments;
  final String? analysisId;

  /// The user's own parts among [instruments].
  final List<PartRequestEntity> ownParts;
  final TranscriptionEngineEnum engine;
  final MuscriptorSizeEnum muscriptor;
  final ModelSizeEnum isolator;
  final bool fast;
  final LabelModeEnum defaultLabels;
  final Map<String, LabelModeEnum> labels;

  bool get isolating => separation == SeparationModeEnum.instruments;

  bool get usesMuscriptor => engine == TranscriptionEngineEnum.muscriptor;

  /// Whether instruments are told to MuScriptor, as [usesMuscriptor] when [isolating].
  ///
  /// QUIRK: the piano model hears notes, not instruments.
  bool get labelling => isolating && usesMuscriptor;

  /// Tells whether MuScriptor is told nothing about [id]'s instrument.
  bool transcribedAsAny(String id) =>
      ownParts.any((p) => p.id == id && p.label == null);

  Map<String, LabelModeEnum> get sentLabels {
    final labelledInstruments = instruments
        .where(
          (instrument) => instrument.isDrums == false,
        )
        .where((instrument) => transcribedAsAny(instrument.id) == false);

    return {
      for (final instrument in labelledInstruments)
        instrument.id: labels[instrument.id] ?? defaultLabels,
    };
  }

  TranscriptionOptionsEntity get options {
    final options = TranscriptionOptionsEntity(
      engine: engine,
      separation: separation,
      fast: usesMuscriptor && fast,
      isolator: isolator,
      muscriptor: muscriptor,
    );

    if (instruments.isEmpty) {
      return options;
    }

    return options.withHints(
      [for (final instrument in instruments) instrument.id],
      labels: isolating ? sentLabels : const {},
      parts: isolating ? ownParts : const [],
    );
  }

  TranscriptionSetupStoreSetupState copyWith({
    TranscriptionEngineEnum? engine,
    MuscriptorSizeEnum? muscriptor,
    ModelSizeEnum? isolator,
    bool? fast,
    LabelModeEnum? defaultLabels,
    Map<String, LabelModeEnum>? labels,
  }) {
    return TranscriptionSetupStoreSetupState(
      project: project,
      range: range,
      separation: separation,
      instruments: instruments,
      analysisId: analysisId,
      ownParts: ownParts,
      engine: engine ?? this.engine,
      muscriptor: muscriptor ?? this.muscriptor,
      isolator: isolator ?? this.isolator,
      fast: fast ?? this.fast,
      defaultLabels: defaultLabels ?? this.defaultLabels,
      labels: labels ?? this.labels,
    );
  }
}

class TranscriptionSetupStoreTranscribingState
    extends TranscriptionSetupStoreSuccessState {
  const TranscriptionSetupStoreTranscribingState(
    this.setup, {
    this.cancelling = false,
  });

  final TranscriptionSetupStoreSetupState setup;
  final bool cancelling;
}

/// The [TranscriptionSetupStoreSetupState] the server refused while another GPU task ran.
class TranscriptionSetupStoreBusyState
    extends TranscriptionSetupStoreSuccessState {
  const TranscriptionSetupStoreBusyState(
    this.setup, {
    required this.task,
    this.cancelling = false,
  });

  final TranscriptionSetupStoreSetupState setup;
  final String task;
  final bool cancelling;
}

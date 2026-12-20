import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';

class InstrumentsStore extends ChangeNotifier
    implements ValueListenable<InstrumentsStoreState> {
  final filter = TextEditingController();

  final ownName = TextEditingController();

  final ownPrompt = TextEditingController();

  InstrumentsStoreState _state = InstrumentsStoreState.initial();

  InstrumentsStoreState get state => _state;

  set state(InstrumentsStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  InstrumentsStoreState get value => _state;

  bool get canAddOwn => ownPrompt.text.trim().isNotEmpty;

  @override
  void dispose() {
    filter.dispose();
    ownName.dispose();
    ownPrompt.dispose();
    super.dispose();
  }
}

sealed class InstrumentsStoreState {
  const InstrumentsStoreState();

  factory InstrumentsStoreState.initial() = InstrumentsStoreInitialState;

  factory InstrumentsStoreState.loading() = InstrumentsStoreLoadingState;

  factory InstrumentsStoreState.failure(Failure failure) =
      InstrumentsStoreFailureState;

  factory InstrumentsStoreState.success({
    required ProjectEntity project,
    required ClipEntity range,
    required InstrumentDetectionEntity detection,
    required SeparationModeEnum separation,
    required Set<String> chosen,
    required List<InstrumentHintEntity> presets,
  }) = InstrumentsStoreSuccessState;
}

class InstrumentsStoreInitialState extends InstrumentsStoreState {
  const InstrumentsStoreInitialState();
}

class InstrumentsStoreLoadingState extends InstrumentsStoreState {
  const InstrumentsStoreLoadingState();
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
    this.own = const [],
    this.draftLabel,
  });

  final ProjectEntity project;
  final ClipEntity range;
  final InstrumentDetectionEntity detection;
  final SeparationModeEnum separation;
  final Set<String> chosen;

  /// The instruments MuScriptor knows, and drums, that an [own] part can be.
  final List<InstrumentHintEntity> presets;

  /// The parts the user described, isolated beside the [chosen] ones.
  final List<PartRequestEntity> own;
  final String? draftLabel;

  bool get isolating => separation == SeparationModeEnum.instruments;

  /// The instruments sent, [chosen] ones with drums only when [isolating].
  ///
  /// QUIRK: drums are isolated for playback only.
  Set<String> get sent =>
      isolating ? chosen : chosen.where((id) => id != 'drums').toSet();

  List<PartRequestEntity> get sentOwn => isolating ? own : const [];

  bool get canContinue =>
      !isolating || chosen.any((id) => id != 'drums') || own.isNotEmpty;

  List<InstrumentHintEntity> get labels =>
      presets.where((part) => part.id != 'drums').toList();

  List<String> get sentInDetectionOrder {
    final detected = [
      for (final instrument in detection.instruments) instrument.id,
    ].where(sent.contains).toList();

    return [
      ...detected,
      ...sent.where((id) => !detected.contains(id)),
      for (final part in sentOwn) part.id,
    ];
  }

  List<DetectedInstrumentEntity> listedFor(String filter) {
    final query = filter.trim().toLowerCase();

    bool isListed(DetectedInstrumentEntity instrument) {
      final isChosen = chosen.contains(instrument.id);
      final matchesQuery = instrument.name.toLowerCase().contains(query);

      return query.isEmpty || isChosen || matchesQuery;
    }

    return detection.instruments.where(isListed).toList();
  }

  Duration get estimate => detection.estimate.forMode(separation, {
    ...sent,
    for (final part in sentOwn) part.id,
  }, isFast: false);

  InstrumentsStoreSuccessState copyWith({
    SeparationModeEnum? separation,
    Set<String>? chosen,
    List<PartRequestEntity>? own,
    String? Function()? draftLabel,
  }) {
    return InstrumentsStoreSuccessState(
      project: project,
      range: range,
      detection: detection,
      presets: presets,
      separation: separation ?? this.separation,
      chosen: chosen ?? this.chosen,
      own: own ?? this.own,
      draftLabel: draftLabel == null ? this.draftLabel : draftLabel(),
    );
  }
}

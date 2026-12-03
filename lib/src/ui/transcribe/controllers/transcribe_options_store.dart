import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/picked_file_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';

/// How the next transcription runs (the options bar), and what it runs on.
class TranscribeOptionsStore extends ChangeNotifier
    implements ValueListenable<TranscribeOptionsStore> {
  @override
  TranscribeOptionsStore get value => this;

  TranscriptionEngine _engine = TranscriptionEngine.muscriptor;
  SeparationMode _separation = SeparationMode.instruments;
  bool _fast = false;
  ModelSize _isolator = ModelSize.large;
  ModelSize _detector = ModelSize.large;
  MuscriptorSize _muscriptor = MuscriptorSize.large;
  final Set<String> _hints = {};
  List<InstrumentHintEntity> _availableHints = const [];
  PickedFileEntity? _file;

  TranscriptionEngine get engine => _engine;

  SeparationMode get separation => _separation;

  bool get fast => _fast;

  /// Which SAM Audio isolates instruments.
  ModelSize get isolator => _isolator;

  /// Which PE-A-Frame analyzes.
  ModelSize get detector => _detector;

  /// MuScriptor's size, when it transcribes.
  MuscriptorSize get muscriptor => _muscriptor;

  set muscriptor(MuscriptorSize value) {
    _muscriptor = value;
    notifyListeners();
  }

  set detector(ModelSize value) {
    _detector = value;
    notifyListeners();
  }

  /// Instrument ids the song contains (empty = detect them).
  Set<String> get hints => Set.unmodifiable(_hints);

  /// Instruments MuScriptor knows, from the server (empty while unknown).
  List<InstrumentHintEntity> get availableHints => _availableHints;

  /// The recording last picked on this device.
  PickedFileEntity? get file => _file;

  /// Whether the options use hints (see [optionsUseHints]).
  bool get hintsApply =>
      _availableHints.isNotEmpty && optionsUseHints(_engine, _separation);

  set engine(TranscriptionEngine value) {
    _engine = value;
    notifyListeners();
  }

  set separation(SeparationMode value) {
    _separation = value;
    notifyListeners();
  }

  set fast(bool value) {
    _fast = value;
    notifyListeners();
  }

  set isolator(ModelSize value) {
    _isolator = value;
    notifyListeners();
  }

  set availableHints(List<InstrumentHintEntity> value) {
    _availableHints = value;
    notifyListeners();
  }

  set file(PickedFileEntity? value) {
    _file = value;
    notifyListeners();
  }

  void setHint(String id, {required bool selected}) {
    selected ? _hints.add(id) : _hints.remove(id);
    notifyListeners();
  }

  void clearHints() {
    _hints.clear();
    notifyListeners();
  }

  TranscriptionOptionsEntity options({required bool simplify}) {
    return TranscriptionOptionsEntity(
      engine: _engine,
      separation: _separation,
      simplify: simplify,
      fast: _engine == TranscriptionEngine.muscriptor && _fast,
      hints: hintsApply ? _hints.toList() : const [],
      isolator: _isolator,
      muscriptor: _muscriptor,
    );
  }
}

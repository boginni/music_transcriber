import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../domain/dto/entities/transcription/synth_instrument_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../audio/wavetable_synth.dart' as synth;

/// The on-device synthesizer.
class SynthDatasource {
  const SynthDatasource();

  List<SynthInstrumentEntity> get instruments => [
    for (final e in synth.instruments.entries)
      SynthInstrumentEntity(program: e.key, name: e.value.$1),
  ];

  /// Renders on a background isolate: a whole song's part takes a moment.
  Future<Int16List> synthesize(SynthesizeParamsEntity params) {
    return compute(_render, (params.notes, params.program));
  }

  static Int16List _render((Float64List, int) args) {
    return synth.synthesize(args.$1, args.$2);
  }
}

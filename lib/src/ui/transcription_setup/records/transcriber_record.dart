import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/muscriptor_size_enum.dart';
import '../../../domain/dto/entities/transcription/transcription_engine_enum.dart';

/// A model to pick: a [TranscriptionEngineEnum], sized when it comes in sizes.
@immutable
class TranscriberRecord {
  const TranscriberRecord(this.engine, [this.size]);

  final TranscriptionEngineEnum engine;
  final MuscriptorSizeEnum? size;

  @override
  bool operator ==(Object other) =>
      other is TranscriberRecord &&
      other.engine == engine &&
      other.size == size;

  @override
  int get hashCode => Object.hash(engine, size);
}

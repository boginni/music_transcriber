import 'package:sheet_music/sheet_music.dart';
import 'dart:typed_data';

import 'detected_instrument_entity.dart';
import 'history_entity.dart';
import 'recording_entity.dart';
import 'separation_mode_enum.dart';
import 'transcription_engine_enum.dart';

class SheetEntity {
  final String id;

  final String title;

  final String name;

  final String? projectId;
  final String? clipId;

  final String? analysisId;
  final TranscriptionEngineEnum engine;

  final SeparationModeEnum separation;

  final List<DetectedInstrumentEntity> detected;
  final bool simplify;

  final HistoryEntity? history;
  final TimingEntity timing;

  final String key;

  final List<SheetPartEntity> parts;
  final List<SkippedPartEntity> skipped;
  final String mixUrl;
  final String? drumsUrl;
  final String midiUrl;
  final String musicXmlUrl;
  final ScoreEntity score;

  /// The [ClipEntity] transcribed, or null for the whole recording.
  ///
  /// Every time in the sheet and its audio starts at its [ClipEntity.start].
  final ClipEntity? clip;

  const SheetEntity({
    required this.id,
    required this.title,
    this.name = '',
    this.projectId,
    this.clipId,
    this.analysisId,
    required this.engine,
    required this.separation,
    required this.detected,
    required this.simplify,
    this.history,
    required this.timing,
    required this.key,
    required this.parts,
    required this.skipped,
    required this.mixUrl,
    required this.drumsUrl,
    required this.midiUrl,
    required this.musicXmlUrl,
    required this.score,
    this.clip,
  });

  Iterable<SheetPartEntity> get includedParts => parts.where((p) => p.included);
}

class SheetPartEntity {
  final String id;
  final String name;

  final int noteCount;

  final bool included;

  final String? originalUrl;

  final int program;

  /// Whether the part is drums, with [playNotes] as General MIDI drum keys.
  ///
  /// The [program] is then a kit.
  final bool percussion;

  /// The [SheetPartEntity]'s notes as heard, flat, empty when off the sheet.
  ///
  /// ```
  /// [start_s, end_s, midi, start_s, end_s, midi, ...]
  /// ```
  final Float64List playNotes;

  const SheetPartEntity({
    required this.id,
    required this.name,
    required this.noteCount,
    required this.included,
    required this.originalUrl,
    required this.program,
    required this.playNotes,
    this.percussion = false,
  });
}

class SkippedPartEntity {
  final String id;
  final String name;
  final String reason;
  final String? originalUrl;

  const SkippedPartEntity({
    required this.id,
    required this.name,
    required this.reason,
    required this.originalUrl,
  });
}

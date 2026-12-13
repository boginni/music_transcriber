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

  /// The part of the recording transcribed (null: all of it). Every time in
  /// the sheet and its audio starts at the clip's start.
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

  /// Drums: playNotes are General MIDI drum keys and program is a kit.
  final bool percussion;

  /// What it sounds like, flat: start_s, end_s, midi, start_s, ...
  /// Empty when it is not on the sheet.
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

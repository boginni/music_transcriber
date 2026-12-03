import 'dart:typed_data';

import 'detected_instrument_entity.dart';
import 'history_entity.dart';
import 'recording_entity.dart';
import 'score_entity.dart';
import 'separation_mode.dart';
import 'timing_entity.dart';
import 'transcription_engine.dart';

/// A transcription ready to read and play: the server's answer to
/// transcribing, re-scoring or reopening a job.
class SheetEntity {
  /// The job id: reopens, re-scores or re-transcribes this one.
  final String id;

  /// The project's title.
  final String title;

  /// Given by the user; empty: described by its settings.
  final String name;

  /// Its project and the clip it transcribes (null: saved before projects).
  final String? projectId;
  final String? clipId;

  /// The analysis it followed, if any.
  final String? analysisId;
  final TranscriptionEngine engine;

  /// What the engine heard.
  final SeparationMode separation;

  /// Instruments found and cut out ([SeparationMode.instruments]), most
  /// present first; otherwise empty.
  final List<DetectedInstrumentEntity> detected;
  final bool simplify;

  /// Every version of the notes; null from servers without history.
  final HistoryEntity? history;
  final TimingEntity timing;

  /// Detected key, e.g. "A minor".
  final String key;

  /// Every part found, in score order (also the ones not on the sheet).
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

  /// Notes detected for this part.
  final int noteCount;

  /// Whether it is on the sheet.
  final bool included;

  /// The separated recording of this part, if instruments were separated.
  final String? originalUrl;

  /// General MIDI program it is played with.
  final int program;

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
  });
}

/// A part that was found but left out (nearly silent, too few notes).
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

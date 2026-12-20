import 'dart:typed_data';

import '../../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import '../../../../domain/dto/entities/transcription/sheet_entity.dart';
import 'history_model.dart';
import 'recording_model.dart';
import 'score_model.dart';
import 'timing_model.dart';
import 'transcription_engine_model.dart';

class SheetModel extends SheetEntity {
  const SheetModel({
    required super.id,
    required super.title,
    super.name,
    super.projectId,
    super.clipId,
    super.analysisId,
    required super.engine,
    required super.separation,
    required super.detected,
    required super.simplify,
    super.history,
    required super.timing,
    required super.key,
    required super.parts,
    required super.skipped,
    required super.mixUrl,
    required super.drumsUrl,
    required super.midiUrl,
    required super.musicXmlUrl,
    required super.score,
    super.clip,
  });

  factory SheetModel.fromJson(
    Map<String, dynamic> json, {
    required String baseUrl,
  }) {
    String url(Object? path) => '$baseUrl$path';
    String? optionalUrl(Object? path) => path == null ? null : url(path);

    return SheetModel(
      id: json['id'] as String,
      title: json['title'] as String,
      name: json['name'] as String? ?? '',
      projectId: json['project'] as String?,
      clipId: json['clip_id'] as String?,
      analysisId: json['analysis'] as String?,
      engine: transcriptionEngineFromJson(json['engine']),
      separation: SeparationModeEnum.fromJson(
        json['separation'],
        wasSeparated: json['separated'] as bool,
      ),
      detected: [
        for (final instrument
            in (json['detected'] as List? ?? const [])
                .cast<Map<String, dynamic>>())
          DetectedInstrumentEntity(
            id: instrument['id'] as String,
            name: instrument['name'] as String,
            share: (instrument['share'] as num).toDouble(),
          ),
      ],
      simplify: json['simplify'] as bool,
      history: HistoryModel.fromJson(json['history']),
      timing: TimingModel.fromJson(json['timing'] as Map<String, dynamic>),
      key: json['key'] as String,
      parts: [
        for (final part in (json['parts'] as List).cast<Map<String, dynamic>>())
          SheetPartModel.fromJson(
            part,
            originalUrl: optionalUrl(part['original']),
          ),
      ],
      skipped: [
        for (final skipped
            in (json['skipped'] as List).cast<Map<String, dynamic>>())
          SkippedPartEntity(
            id: skipped['id'] as String,
            name: skipped['name'] as String,
            reason: skipped['reason'] as String,
            originalUrl: optionalUrl(skipped['original']),
          ),
      ],
      mixUrl: url(json['mix']),
      drumsUrl: optionalUrl(json['drums']),
      midiUrl: url(json['midi']),
      musicXmlUrl: url(json['musicxml']),
      score: ScoreModel.fromJson(json['score'] as Map<String, dynamic>),
      clip: ClipModel.fromJson(json['clip']),
    );
  }
}

class SheetPartModel extends SheetPartEntity {
  const SheetPartModel({
    required super.id,
    required super.name,
    required super.noteCount,
    required super.included,
    required super.originalUrl,
    required super.program,
    required super.playNotes,
    super.percussion,
  });

  factory SheetPartModel.fromJson(
    Map<String, dynamic> json, {
    required String? originalUrl,
  }) {
    final play = (json['play'] as List?)?.cast<List<dynamic>>() ?? const [];

    return SheetPartModel(
      id: json['id'] as String,
      name: json['name'] as String,
      noteCount: json['notes'] as int,
      included: json['included'] as bool,
      originalUrl: originalUrl,
      program: json['program'] as int,
      percussion: json['percussion'] as bool? ?? false,
      playNotes: Float64List.fromList([
        for (final number in play.expand((note) => note))
          (number as num).toDouble(),
      ]),
    );
  }
}

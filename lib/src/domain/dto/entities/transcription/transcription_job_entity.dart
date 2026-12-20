import 'label_mode_enum.dart';
import 'model_size_enum.dart';
import 'muscriptor_size_enum.dart';
import 'recording_entity.dart';
import 'separation_mode_enum.dart';
import 'transcription_engine_enum.dart';

class TranscriptionJobEntity {
  final String id;

  final String name;
  final String title;
  final DateTime created;

  final Duration? duration;
  final TranscriptionEngineEnum engine;
  final SeparationModeEnum separation;
  final bool fast;

  final ModelSizeEnum? isolator;

  /// The instruments not labelled with every chosen one, by [LabelModeEnum].
  final Map<String, LabelModeEnum> labels;

  final MuscriptorSizeEnum? muscriptor;

  final List<String> hints;

  final List<String> parts;

  final ClipEntity? clip;

  final String? clipId;

  final String? analysisId;

  const TranscriptionJobEntity({
    required this.id,
    this.name = '',
    required this.title,
    required this.created,
    required this.duration,
    required this.engine,
    required this.separation,
    required this.fast,
    this.isolator,
    this.labels = const {},
    this.muscriptor,
    required this.hints,
    required this.parts,
    this.clip,
    this.clipId,
    this.analysisId,
  });
}

import 'label_mode.dart';
import 'model_size.dart';
import 'recording_entity.dart';
import 'separation_mode.dart';
import 'transcription_engine.dart';

class TranscriptionJobEntity {
  final String id;

  final String name;
  final String title;
  final DateTime created;

  final Duration? duration;
  final TranscriptionEngine engine;
  final SeparationMode separation;
  final bool fast;

  final ModelSize? isolator;

  // Instruments (names) whose cut wasn't labelled with every chosen one.
  final Map<String, LabelMode> labels;

  final MuscriptorSize? muscriptor;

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

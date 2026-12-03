import 'label_mode.dart';
import 'model_size.dart';
import 'recording_entity.dart';
import 'separation_mode.dart';
import 'transcription_engine.dart';

/// A transcription, as listed in its project.
class TranscriptionJobEntity {
  final String id;

  /// Given by the user; empty: described by its settings.
  final String name;
  final String title;
  final DateTime created;

  /// Recording length.
  final Duration? duration;
  final TranscriptionEngine engine;
  final SeparationMode separation;
  final bool fast;

  /// Which SAM Audio isolated the instruments (null: not isolated).
  final ModelSize? isolator;

  /// Instruments (names) whose cut wasn't labelled with every chosen one.
  final Map<String, LabelMode> labels;

  /// MuScriptor's size (null: the piano model transcribed).
  final MuscriptorSize? muscriptor;

  /// Instruments the user named (names).
  final List<String> hints;

  /// Parts found (names).
  final List<String> parts;

  /// The part of the recording transcribed; null: all of it.
  final ClipEntity? clip;

  /// The project's clip it transcribes.
  final String? clipId;

  /// The analysis it followed, if any.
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

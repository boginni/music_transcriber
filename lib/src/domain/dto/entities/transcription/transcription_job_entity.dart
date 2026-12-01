import 'recording_entity.dart';
import 'separation_mode.dart';
import 'transcription_engine.dart';

/// A saved transcription, as listed in the library.
class TranscriptionJobEntity {
  final String id;
  final String title;
  final DateTime created;

  /// Recording length.
  final Duration? duration;
  final TranscriptionEngine engine;
  final SeparationMode separation;
  final bool fast;

  /// Instruments the user named (names).
  final List<String> hints;

  /// Parts found (names).
  final List<String> parts;

  /// The part of the recording transcribed; null: all of it.
  final ClipEntity? clip;

  const TranscriptionJobEntity({
    required this.id,
    required this.title,
    required this.created,
    required this.duration,
    required this.engine,
    required this.separation,
    required this.fast,
    required this.hints,
    required this.parts,
    this.clip,
  });
}

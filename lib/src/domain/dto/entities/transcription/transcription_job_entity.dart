import 'transcription_engine.dart';

/// A saved transcription, as listed in the library.
class TranscriptionJobEntity {
  final String id;
  final String title;
  final DateTime created;

  /// Recording length.
  final Duration? duration;
  final TranscriptionEngine engine;
  final bool separated;
  final bool fast;

  /// Instruments MuScriptor was told to look for (names).
  final List<String> hints;

  /// Parts found (names).
  final List<String> parts;

  const TranscriptionJobEntity({
    required this.id,
    required this.title,
    required this.created,
    required this.duration,
    required this.engine,
    required this.separated,
    required this.fast,
    required this.hints,
    required this.parts,
  });
}

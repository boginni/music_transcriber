import '../../../../domain/dto/entities/transcription/transcription_engine_enum.dart';

/// Returns the [TranscriptionEngineEnum] a job was made with, by [name].
///
/// QUIRK: jobs from an engine this app doesn't know, one since removed, open as
/// [TranscriptionEngineEnum.muscriptor]: their notes are all that matters, and
/// one old job mustn't break the whole library.
TranscriptionEngineEnum transcriptionEngineFromJson(Object? name) =>
    TranscriptionEngineEnum.values.asNameMap()[name] ??
    TranscriptionEngineEnum.muscriptor;

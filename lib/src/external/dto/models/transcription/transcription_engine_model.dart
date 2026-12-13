import '../../../../domain/dto/entities/transcription/transcription_engine_enum.dart';

/// The engine a job was made with. Jobs from an engine this app doesn't know
/// (one since removed, e.g. an experiment) still open, shown as MuScriptor:
/// their notes are all that matters, and one old job mustn't break the
/// whole library.
TranscriptionEngineEnum transcriptionEngineFromJson(Object? name) =>
    TranscriptionEngineEnum.values.asNameMap()[name] ??
    TranscriptionEngineEnum.muscriptor;

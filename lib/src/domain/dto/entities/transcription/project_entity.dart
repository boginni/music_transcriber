import 'model_size_enum.dart';
import 'music_style_enum.dart';
import 'recording_entity.dart';
import 'separation_mode_enum.dart';
import 'transcription_job_entity.dart';

class ProjectSummaryEntity {
  final String id;
  final String title;
  final DateTime created;
  final Duration duration;
  final int clips;
  final int analyses;
  final int transcriptions;

  const ProjectSummaryEntity({
    required this.id,
    required this.title,
    required this.created,
    required this.duration,
    required this.clips,
    required this.analyses,
    required this.transcriptions,
  });
}

class ProjectEntity {
  final String id;
  final String title;
  final DateTime created;
  final Duration duration;

  /// The waveform: loudest sample per slice, 0..1, evenly over duration.
  final List<double> peaks;

  final String url;

  final List<ProjectClipEntity> clips;

  final List<AnalysisSummaryEntity> analyses;

  final List<TranscriptionJobEntity> transcriptions;

  const ProjectEntity({
    required this.id,
    required this.title,
    required this.created,
    required this.duration,
    required this.peaks,
    required this.url,
    this.clips = const [],
    this.analyses = const [],
    this.transcriptions = const [],
  });

  RecordingEntity get recording => RecordingEntity(
    id: id,
    title: title,
    duration: duration,
    peaks: peaks,
    url: url,
  );

  ProjectClipEntity? clip(String? id) {
    for (final candidate in clips) {
      if (candidate.id == id) {
        return candidate;
      }
    }

    return null;
  }

  List<AnalysisSummaryEntity> analysesOf(String clipId) => [
    for (final analysis in analyses)
      if (analysis.clipId == clipId) analysis,
  ];

  /// The analyses already made of range (the server keeps one clip per
  /// range, to 50 ms), newest first.
  List<AnalysisSummaryEntity> analysesOfRange(ClipEntity range) {
    const near = Duration(milliseconds: 50);

    bool close(Duration firstTime, Duration secondTime) =>
        (firstTime - secondTime).abs() <= near;

    return [
      for (final clip in clips)
        if (close(clip.start, range.start) && close(clip.end, range.end))
          ...analysesOf(clip.id),
    ];
  }

  List<TranscriptionJobEntity> transcriptionsOf(String clipId) => [
    for (final transcription in transcriptions)
      if (transcription.clipId == clipId) transcription,
  ];

  /// Transcriptions whose clip is gone (from before clips existed).
  List<TranscriptionJobEntity> get unclipped => [
    for (final transcription in transcriptions)
      if (clip(transcription.clipId) == null) transcription,
  ];
}

class ProjectClipEntity extends ClipEntity {
  final String id;

  final String name;

  const ProjectClipEntity({
    required this.id,
    required super.start,
    required super.end,
    this.name = '',
  });
}

class AnalysisSummaryEntity {
  final String id;

  final String name;
  final String clipId;
  final DateTime created;
  final MusicStyleEnum? style;

  final SeparationModeEnum? recommended;

  final List<String> suggested;

  final ModelSizeEnum detector;

  const AnalysisSummaryEntity({
    required this.id,
    required this.name,
    required this.clipId,
    required this.created,
    this.style,
    this.recommended,
    this.suggested = const [],
    this.detector = ModelSizeEnum.large,
  });
}

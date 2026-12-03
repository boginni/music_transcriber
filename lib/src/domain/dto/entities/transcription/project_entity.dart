import 'model_size.dart';
import 'instrument_detection_entity.dart';
import 'recording_entity.dart';
import 'separation_mode.dart';
import 'transcription_job_entity.dart';

/// A project as listed on the home page: one recording, and how much was
/// done with it.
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

/// One recording and everything done with it: the parts of it chosen
/// ([clips]), their [analyses] and their [transcriptions]. Each analysis and
/// each transcription is of one clip.
class ProjectEntity {
  final String id;
  final String title;
  final DateTime created;
  final Duration duration;

  /// The waveform: loudest sample per slice, 0..1, evenly over [duration].
  final List<double> peaks;

  /// The recording, to play it.
  final String url;

  /// By start.
  final List<ProjectClipEntity> clips;

  /// Newest first.
  final List<AnalysisSummaryEntity> analyses;

  /// Newest first.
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

  /// The recording, as the waveform and player see it.
  RecordingEntity get recording => RecordingEntity(
    id: id,
    title: title,
    duration: duration,
    peaks: peaks,
    url: url,
  );

  ProjectClipEntity? clip(String? id) {
    for (final c in clips) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  List<AnalysisSummaryEntity> analysesOf(String clipId) => [
    for (final a in analyses)
      if (a.clipId == clipId) a,
  ];

  /// The analyses already made of [range] (the server keeps one clip per
  /// range, to 50 ms), newest first.
  List<AnalysisSummaryEntity> analysesOfRange(ClipEntity range) {
    const near = Duration(milliseconds: 50);
    bool close(Duration a, Duration b) => (a - b).abs() <= near;
    return [
      for (final clip in clips)
        if (close(clip.start, range.start) && close(clip.end, range.end))
          ...analysesOf(clip.id),
    ];
  }

  List<TranscriptionJobEntity> transcriptionsOf(String clipId) => [
    for (final t in transcriptions)
      if (t.clipId == clipId) t,
  ];

  /// Transcriptions whose clip is gone (from before clips existed).
  List<TranscriptionJobEntity> get unclipped => [
    for (final t in transcriptions)
      if (clip(t.clipId) == null) t,
  ];
}

/// A part of a project's recording (the whole of it included).
class ProjectClipEntity extends ClipEntity {
  final String id;

  /// Given by the user; empty: shown by its times.
  final String name;

  const ProjectClipEntity({
    required this.id,
    required super.start,
    required super.end,
    this.name = '',
  });
}

/// An analysis as listed in its project.
class AnalysisSummaryEntity {
  final String id;

  /// Given by the user; empty: described by what it found.
  final String name;
  final String clipId;
  final DateTime created;
  final MusicStyle? style;

  /// How it recommended transcribing the clip.
  final SeparationMode? recommended;

  /// Instruments it suggested (names), drums left out.
  final List<String> suggested;

  /// Which PE-A-Frame heard it.
  final ModelSize detector;

  const AnalysisSummaryEntity({
    required this.id,
    required this.name,
    required this.clipId,
    required this.created,
    this.style,
    this.recommended,
    this.suggested = const [],
    this.detector = ModelSize.large,
  });
}

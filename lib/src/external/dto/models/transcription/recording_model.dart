import '../../../../domain/dto/entities/transcription/recording_entity.dart';

Duration _seconds(num value) =>
    Duration(microseconds: (value * 1000000).round());

/// `POST /recordings` and `POST /jobs/{id}/recording`.
class RecordingModel extends RecordingEntity {
  const RecordingModel({
    required super.id,
    required super.title,
    required super.duration,
    required super.peaks,
    required super.url,
  });

  /// [baseUrl] prefixes the server's path to the audio.
  factory RecordingModel.fromJson(
    Map<String, dynamic> json, {
    required String baseUrl,
  }) {
    return RecordingModel(
      id: json['id'] as String,
      title: json['title'] as String,
      duration: _seconds(json['duration'] as num),
      peaks: [
        for (final p in json['peaks'] as List) (p as num).toDouble(),
      ],
      url: '$baseUrl${json['url']}',
    );
  }
}

class ClipModel extends ClipEntity {
  const ClipModel({required super.start, required super.end});

  /// `[start, end]` in seconds, or null (all of the recording).
  static ClipEntity? fromJson(Object? json) {
    if (json is! List || json.length != 2) {
      return null;
    }
    return ClipModel(
      start: _seconds(json[0] as num),
      end: _seconds(json[1] as num),
    );
  }

  /// Form fields `start` and `end`, in seconds.
  static Map<String, String> toForm(ClipEntity clip) => {
    'start': (clip.start.inMilliseconds / 1000).toString(),
    'end': (clip.end.inMilliseconds / 1000).toString(),
  };
}

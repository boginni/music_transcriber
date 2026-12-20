import '../../../../domain/dto/entities/transcription/recording_entity.dart';

Duration _seconds(num seconds) =>
    Duration(microseconds: (seconds * 1000000).round());

class RecordingModel extends RecordingEntity {
  const RecordingModel({
    required super.id,
    required super.title,
    required super.duration,
    required super.peaks,
    required super.url,
  });

  factory RecordingModel.fromJson(
    Map<String, dynamic> json, {
    required String baseUrl,
  }) {
    return RecordingModel(
      id: json['id'] as String,
      title: json['title'] as String,
      duration: _seconds(json['duration'] as num),
      peaks: [
        for (final peak in json['peaks'] as List) (peak as num).toDouble(),
      ],
      url: '$baseUrl${json['url']}',
    );
  }
}

class ClipModel extends ClipEntity {
  const ClipModel({required super.start, required super.end});

  /// Parses a [ClipEntity] from `[start, end]` seconds, or null for all.
  static ClipEntity? fromJson(Object? json) {
    if (json is! List || json.length != 2) {
      return null;
    }

    return ClipModel(
      start: _seconds(json[0] as num),
      end: _seconds(json[1] as num),
    );
  }

  static Map<String, String> toForm(ClipEntity clip) => {
    'start': (clip.start.inMilliseconds / 1000).toString(),
    'end': (clip.end.inMilliseconds / 1000).toString(),
  };
}

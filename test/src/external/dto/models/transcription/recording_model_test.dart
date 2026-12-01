import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/recording_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('given an opened recording then its waveform and url are parsed', () {
    final recording = RecordingModel.fromJson({
      'id': 'fedcba987654',
      'title': 'song',
      'duration': 350.8,
      'peaks': [0.5, 1, 0.25],
      'url': '/files/fedcba987654/recording.wav',
    }, baseUrl: 'http://127.0.0.1:8765');

    expect(recording.duration, const Duration(milliseconds: 350800));
    expect(recording.peaks, [0.5, 1.0, 0.25]);
    expect(
      recording.url,
      'http://127.0.0.1:8765/files/fedcba987654/recording.wav',
    );
    expect(recording.whole.end, recording.duration);
  });

  test('given a clip then it goes both ways in seconds', () {
    final clip = ClipModel.fromJson([80, 140.5])!;

    expect(
      clip,
      const ClipEntity(
        start: Duration(seconds: 80),
        end: Duration(milliseconds: 140500),
      ),
    );
    expect(ClipModel.toForm(clip), {'start': '80.0', 'end': '140.5'});
    expect(ClipModel.fromJson(null), isNull);
  });
}

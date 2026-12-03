import 'package:music_transcriber/src/domain/dto/entities/transcription/isolator_model_size.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine.dart';
import 'package:music_transcriber/src/external/dto/params/transcription/transcription_params_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'given instrument separation with named instruments '
    'when sent '
    'then the server gets the mode and the instruments to cut out',
    () {
      const options = TranscriptionOptionsModel(
        engine: TranscriptionEngine.piano,
        hints: ['acoustic_piano', 'voice'],
      );

      expect(options.toJson(), {
        'engine': 'piano',
        'separation': 'instruments',
        'simplify': 'true',
        'fast': 'false',
        'instruments': 'acoustic_piano,voice',
        'isolator': 'large',
      });
    },
  );

  test(
    'given Demucs stems '
    'when sent '
    'then no instruments are named (the stems are fixed)',
    () {
      const options = TranscriptionOptionsModel(
        separation: SeparationMode.stems,
        hints: ['voice'],
      );

      expect(options.toJson()['separation'], 'stems');
      expect(options.toJson().containsKey('instruments'), isFalse);
      expect(options.toJson().containsKey('isolator'), isFalse);
    },
  );

  test(
    'given the small isolator chosen '
    'when isolating '
    'then the server is told to use it',
    () {
      const options = TranscriptionOptionsModel(
        hints: ['violin'],
        isolator: IsolatorModelSize.small,
      );

      expect(options.toJson()['isolator'], 'small');
    },
  );

  test('given a rescore then parts and simplify are sent', () {
    const params = RescoreParamsModel(
      jobId: 'abcdef012345',
      partIds: ['violin', 'flutes'],
      simplify: false,
    );

    expect(params.toJson(), {'parts': 'violin,flutes', 'simplify': 'false'});
  });
}

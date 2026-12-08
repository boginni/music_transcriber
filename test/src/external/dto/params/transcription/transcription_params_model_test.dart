import 'package:music_transcriber/src/domain/dto/entities/transcription/label_mode_enum.dart';
import 'dart:convert';

import 'package:music_transcriber/src/domain/dto/entities/transcription/part_request_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine_enum.dart';
import 'package:music_transcriber/src/external/dto/params/transcription/transcription_params_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/model_size_enum.dart';

void main() {
  test(
    'given instrument separation with named instruments '
    'when sent '
    'then the server gets the mode and the instruments to cut out',
    () {
      const options = TranscriptionOptionsModel(
        engine: TranscriptionEngineEnum.piano,
        hints: ['acoustic_piano', 'voice'],
      );

      expect(options.toJson(), {
        'engine': 'piano',
        'separation': 'instruments',
        'simplify': 'true',
        'fast': 'false',
        'instruments': 'acoustic_piano,voice',
        'isolator': 'large',
        'labels': '',
      });
    },
  );

  test(
    'given Demucs stems '
    'when sent '
    'then no instruments are named (the stems are fixed)',
    () {
      const options = TranscriptionOptionsModel(
        separation: SeparationModeEnum.stems,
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
        isolator: ModelSizeEnum.small,
      );

      expect(options.toJson()['isolator'], 'small');
      expect(options.toJson()['labels'], '');
    },
  );

  test(
    'given instruments labelled apart '
    'when isolating '
    'then only those not labelled with every chosen one are listed',
    () {
      const options = TranscriptionOptionsModel(
        hints: ['violin', 'electric_bass', 'acoustic_piano'],
        labels: {
          'violin': LabelModeEnum.own,
          'electric_bass': LabelModeEnum.none,
          'acoustic_piano': LabelModeEnum.all,
        },
      );

      expect(options.toJson()['labels'], 'violin:own,electric_bass:none');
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

  test(
    'given own parts '
    'when sent '
    "then the server gets each one's words and label as JSON",
    () {
      const options = TranscriptionOptionsModel(
        hints: ['violin', 'strings'],
        parts: [
          PartRequestEntity(
            id: 'strings',
            name: 'Strings',
            prompt: 'string chords',
            label: null,
          ),
        ],
      );

      final json = options.toJson();

      expect(json['instruments'], 'violin,strings');
      expect(jsonDecode(json['parts'] as String), [
        {
          'id': 'strings',
          'name': 'Strings',
          'prompt': 'string chords',
          'label': null,
        },
      ]);
      expect(
        const TranscriptionOptionsModel().toJson(),
        isNot(contains('parts')),
      );
    },
  );
}

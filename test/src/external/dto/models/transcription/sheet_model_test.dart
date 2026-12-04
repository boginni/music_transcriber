import 'package:music_transcriber/src/domain/dto/entities/transcription/score_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/transcription_job_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../fixtures/sheet_fixture.dart';

void main() {
  const base = 'http://server';

  test(
    'given the server sheet json '
    'when parsed '
    'then parts, urls and timing are read',
    () {
      final sheet = SheetModel.fromJson(sheetJson(), baseUrl: base);

      expect(sheet.engine, TranscriptionEngine.muscriptor);
      expect(sheet.separation, SeparationMode.instruments);
      expect(sheet.detected.map((d) => d.name), ['Piano', 'Drums']);
      expect(sheet.timing.bpm, 120);
      expect(sheet.timing.secondsAt(0), -0.5);
      expect(sheet.mixUrl, '$base/files/abcdef012345/mix.wav');
      expect(sheet.parts.map((p) => p.id), ['piano', 'bass', 'vocals']);
      expect(sheet.includedParts.map((p) => p.id), ['piano', 'bass']);
      expect(sheet.parts.first.playNotes, [0.0, 0.5, 72, 1.0, 2.0, 76]);
      expect(sheet.parts[1].originalUrl, isNull);
      expect(sheet.parts.last.playNotes, isEmpty);
      expect(sheet.skipped.single.originalUrl, startsWith(base));
    },
  );

  test(
    'given the server score json '
    'when parsed '
    'then elements know their score position, ties and clefs',
    () {
      final score = SheetModel.fromJson(sheetJson(), baseUrl: base).score;

      expect(score.staves, hasLength(3));
      expect(score.groups, [
        [0, 1],
        [2],
      ]);
      expect(score.staves[2].clef, ClefEntity.bass8vb);
      final half = score.staves[0].measures[1][2];
      expect(half.start, 6);
      expect(half.end, 8);
      expect(half.notes.first.tie, TieEntity.start);
      expect(half.notes.first.accidental, '#');
      expect(
        score.staves[0].measures[1][0].notes.single.tiedFromBefore,
        isTrue,
      );
      // E5 on a treble staff: the space above the top line.
      expect(score.staves[0].position(half.notes.first), 9);
    },
  );

  test(
    'given a library entry json '
    'when parsed '
    'then dates and durations are converted',
    () {
      final job = TranscriptionJobModel.fromJson({
        'id': 'x',
        'title': 'Song',
        'created': 1700000000.5,
        'duration': 95.5,
        'engine': 'piano',
        'separated': false,
        'parts': ['Piano'],
      });

      expect(job.created.millisecondsSinceEpoch, 1700000000500);
      // Saved before separation modes: only says whether it was separated.
      expect(job.separation, SeparationMode.none);
      expect(job.duration, const Duration(milliseconds: 95500));
      expect(job.engine, TranscriptionEngine.piano);
      expect(job.fast, isFalse);
      expect(job.hints, isEmpty);
    },
  );

  test(
    'given a sheet with drums '
    'when parsed '
    'then the part is percussion and its staff has a percussion clef and x heads',
    () {
      final json = sheetJson();
      final score = json['score'] as Map<String, dynamic>;
      json['parts'] = [
        ...(json['parts'] as List),
        {
          'id': 'drums',
          'name': 'Drums',
          'notes': 2,
          'included': true,
          'original': '/files/drums.wav',
          'program': 0,
          'percussion': true,
          'play': [
            [0.0, 0.2, 36],
            [0.0, 0.2, 42],
          ],
        },
      ];
      json['score'] = {
        ...score,
        'staves': [
          ...(score['staves'] as List),
          {
            'part': 'drums',
            'name': 'Drums',
            'abbrev': 'Dr.',
            'clef': 'percussion',
            'measures': [
              [
                {
                  'o': 0,
                  'd': 4,
                  'type': 'whole',
                  'dots': 0,
                  'rest': false,
                  'notes': [
                    [3, 4, 0, '', '', ''],
                    [4, 5, 0, '', '', 'x'],
                  ],
                },
              ],
            ],
          },
        ],
      };

      final sheet = SheetModel.fromJson(json, baseUrl: base);

      final drums = sheet.parts.last;
      expect(drums.percussion, isTrue);
      expect(drums.originalUrl, '$base/files/drums.wav');
      final staff = sheet.score.staves.last;
      expect(staff.clef, ClefEntity.percussion);
      final [kick, hat] = staff.measures.first.single.notes;
      expect((staff.position(kick), kick.cross), (1, false));
      expect((staff.position(hat), hat.cross), (9, true));
      expect(sheet.parts.first.percussion, isFalse);
    },
  );
}

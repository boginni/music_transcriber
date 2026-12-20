import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/task_phase_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/task_stage_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine_enum.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/instrument_detection_model.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/server_status_model.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/transcription_job_model.dart';

void main() {
  test('given a detection then instruments and estimate are parsed', () {
    final detection = InstrumentDetectionModel.fromJson({
      'id': 'fedcba987654',
      'title': 'song',
      'duration': 350.8,
      'instruments': [
        {
          'id': 'acoustic_piano',
          'name': 'Piano',
          'share': 0.79,
          'seconds': 277.6,
          'suggested': true,
        },
        {
          'id': 'drums',
          'name': 'Drums',
          'share': 0.3,
          'seconds': 100.0,
          'suggested': false,
        },
      ],
      'estimate': {
        'fixed': 62.0,
        'isolate': 77.2,
        'transcribe': 52.6,
        'transcribe_fast': 21.0,
      },
    });

    expect(detection.duration, const Duration(milliseconds: 350800));
    expect(detection.suggested, {'acoustic_piano'});
    expect(detection.instruments.last.isDrums, isTrue);
    expect(
      detection.estimate.forChoice({'acoustic_piano', 'drums'}, isFast: false),
      const Duration(milliseconds: 62000 + 2 * 77200 + 2 * 52600),
    );
  });

  test('given a status message then GPU and task are parsed', () {
    final status = ServerStatusModel.fromJson({
      'gpu': {
        'name': 'RTX 5070 Ti',
        'used_mb': 4000,
        'total_mb': 16000,
        'server_mb': 2500,
        'util': 40,
        'models': ['detector'],
      },
      'task': {
        'title': 'song',
        'stage': 'transcribe',
        'part': 'acoustic_piano',
        'part_name': 'Piano',
        'step': 2,
        'steps': 4,
        'stage_fraction': 0.5,
        'fraction': 0.6,
        'elapsed': 30.0,
        'loading': 'MuScriptor',
        'phases': [
          {'phase': 'isolate', 'done': 2, 'total': 2, 'fraction': 1.0},
          {'phase': 'transcribe', 'done': 0, 'total': 2, 'fraction': 0.2},
        ],
      },
    });

    expect(status.gpu!.memoryFraction, 0.25);
    expect(status.task!.stage, TaskStageEnum.transcribe);
    expect(status.task!.partName, 'Piano');
    expect(status.task!.remaining, const Duration(seconds: 20));
    expect(status.task!.loadingModel, 'MuScriptor');
    expect(status.task!.phases.map((p) => (p.phase, p.done, p.fraction)), [
      (TaskPhaseEnum.isolate, 2, 1.0),
      (TaskPhaseEnum.transcribe, 0, 0.2),
    ]);
  });

  test('given an idle server without a driver then both are null', () {
    final status = ServerStatusModel.fromJson({'gpu': null, 'task': null});

    expect(status.gpu, isNull);
    expect(status.task, isNull);
  });

  test(
    'given a saved job from an engine the app no longer has '
    'then it still opens (as MuScriptor) instead of breaking the library',
    () {
      final job = TranscriptionJobModel.fromJson({
        'id': 'abcdef012345',
        'title': 'Song',
        'created': 1796150748.0,
        'duration': 51.4,
        'engine': 'yourmt3',
        'separation': 'none',
        'separated': false,
        'parts': ['acoustic_piano'],
      });

      expect(job.engine, TranscriptionEngineEnum.muscriptor);
      expect(job.parts, ['acoustic_piano']);
    },
  );
}

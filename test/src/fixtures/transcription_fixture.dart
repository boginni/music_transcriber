import 'package:music_transcriber/src/domain/dto/entities/transcription/detected_instrument_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/instrument_detection_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/project_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/sheet_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_engine_enum.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/transcription_job_entity.dart';
import 'package:music_transcriber/src/external/dto/models/transcription/sheet_model.dart';

import 'sheet_fixture.dart';

final project = ProjectEntity(
  id: 'fedcba987654',
  title: 'song',
  created: DateTime(2026, 12, 3),
  duration: const Duration(minutes: 6),
  peaks: const [0.5, 1, 0.25],
  url: 'http://s/projects/fedcba987654/files/recording.wav',
  clips: const [projectClip],
  analyses: [
    AnalysisSummaryEntity(
      id: 'a1234567',
      name: '',
      clipId: projectClip.id,
      created: DateTime(2026, 12, 3),
    ),
  ],
  transcriptions: [
    TranscriptionJobEntity(
      id: 'abcdef012345',
      title: 'song',
      created: DateTime(2026, 12, 3),
      duration: const Duration(minutes: 1),
      engine: TranscriptionEngineEnum.muscriptor,
      separation: SeparationModeEnum.none,
      fast: false,
      hints: const [],
      parts: const ['Piano'],
      clipId: projectClip.id,
    ),
  ],
);

const clip = ClipEntity(
  start: Duration(seconds: 80),
  end: Duration(seconds: 140),
);

const projectClip = ProjectClipEntity(
  id: 'c1234567',
  start: Duration(seconds: 80),
  end: Duration(seconds: 140),
);

const detection = InstrumentDetectionEntity(
  id: 'fedcba987654',
  title: 'song',
  duration: Duration(minutes: 6),
  clipId: 'c1234567',
  instruments: [
    DetectedInstrumentEntity(
      id: 'acoustic_piano',
      name: 'Piano',
      share: 0.9,
      suggested: true,
    ),
    DetectedInstrumentEntity(
      id: 'drums',
      name: 'Drums',
      share: 0.8,
      suggested: true,
    ),
    DetectedInstrumentEntity(id: 'cello', name: 'Cello', share: 0.2),
  ],
  estimate: TranscriptionEstimateEntity(
    fixed: Duration(seconds: 60),
    isolate: Duration(seconds: 80),
    transcribe: Duration(seconds: 50),
    transcribeFast: Duration(seconds: 20),
  ),
);

SheetEntity sheet({String id = 'abcdef012345'}) =>
    SheetModel.fromJson(sheetJson(id: id), baseUrl: 'http://s');

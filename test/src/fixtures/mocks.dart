import 'dart:typed_data';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:mocktail/mocktail.dart';
import 'package:music_transcriber/src/domain/failures/server_busy_failure.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/synth_instrument_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/synth_sound.dart';
import 'package:music_transcriber/src/domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/playback_params_entity.dart';
import 'package:music_transcriber/src/domain/dto/params/transcription/transcription_params_entity.dart';
import 'package:music_transcriber/src/domain/repositories/audio_repository.dart';
import 'package:music_transcriber/src/domain/repositories/device_runtime_repository.dart';
import 'package:music_transcriber/src/domain/repositories/lab_repository.dart';
import 'package:music_transcriber/src/domain/repositories/server_process_repository.dart';
import 'package:music_transcriber/src/domain/repositories/server_repository.dart';
import 'package:music_transcriber/src/domain/repositories/transcription_repository.dart';

class MockTranscriptionRepository extends Mock
    implements TranscriptionRepository {}

class MockDeviceRuntimeRepository extends Mock
    implements DeviceRuntimeRepository {}

class MockAudioRepository extends Mock implements AudioRepository {}

class MockServerRepository extends Mock implements ServerRepository {}

class MockServerProcessRepository extends Mock
    implements ServerProcessRepository {}

class MockLabRepository extends Mock implements LabRepository {}

class FakeSynthesizeParams extends Fake implements SynthesizeParamsEntity {}

class FakePlaybackParams extends Fake implements PlaybackParamsEntity {}

class FakeRescoreParams extends Fake implements RescoreParamsEntity {}

class FakeCreateProjectParams extends Fake
    implements CreateProjectParamsEntity {}

class FakeAddClipParams extends Fake implements AddClipParamsEntity {}

class FakeSetInstrumentParams extends Fake
    implements SetInstrumentParamsEntity {}

class FakeAnalyzeClipParams extends Fake implements AnalyzeClipParamsEntity {}

class FakeTranscribeClipParams extends Fake
    implements TranscribeClipParamsEntity {}

class FakeCreateLabExperimentParams extends Fake
    implements CreateLabExperimentParamsEntity {}

void registerFallbacks() {
  registerFallbackValue(SynthSound.soundFont);
  registerFallbackValue(FakeSynthesizeParams());
  registerFallbackValue(FakePlaybackParams());
  registerFallbackValue(FakeRescoreParams());
  registerFallbackValue(FakeCreateProjectParams());
  registerFallbackValue(FakeAddClipParams());
  registerFallbackValue(FakeSetInstrumentParams());
  registerFallbackValue(FakeAnalyzeClipParams());
  registerFallbackValue(FakeTranscribeClipParams());
  registerFallbackValue(FakeCreateLabExperimentParams());
}

MockAudioRepository silentAudio() {
  final audio = MockAudioRepository();
  when(
    () => audio.getInstruments(any()),
  ).thenAnswer((_) async => const Result.success(<SynthInstrumentEntity>[]));
  when(
    () => audio.synthesize(any()),
  ).thenAnswer((_) async => Result.success(Int16List(8)));
  when(
    () => audio.loadRecording(any()),
  ).thenAnswer((_) async => Result.success(Int16List(8)));
  when(
    () => audio.play(any()),
  ).thenAnswer((_) async => const Result.success(Duration.zero));
  return audio;
}

MockServerProcessRepository quietServerProcess() {
  final process = MockServerProcessRepository();
  when(() => process.watch(any())).thenReturn(null);
  when(process.stopWatching).thenReturn(null);
  return process;
}

MockServerRepository quietServer() {
  final server = MockServerRepository();
  when(() => server.watchStatus(any())).thenReturn(null);
  when(server.stopWatchingStatus).thenReturn(null);
  when(server.cancelTask).thenAnswer((_) async => const Result.success(null));
  when(
    server.unloadModels,
  ).thenAnswer((_) async => const Result.success(null));
  return server;
}

class TestBusyFailure extends TestFailure implements ServerBusyFailure {
  const TestBusyFailure(this.task);

  @override
  final String task;
}

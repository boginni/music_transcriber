import 'package:app_assets/app_assets.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';

import '../../domain/environment.dart';
import '../../domain/repositories/audio_repository.dart';
import '../../domain/repositories/device_runtime_repository.dart';
import '../../domain/repositories/lab_repository.dart';
import '../../domain/repositories/server_process_repository.dart';
import '../../domain/repositories/server_repository.dart';
import '../../domain/repositories/shorten_url_repository.dart';
import '../../domain/repositories/transcription_repository.dart';
import '../../external/datasources/audio_output_datasource.dart';
import '../../external/datasources/device_runtime_datasource.dart';
import '../../external/datasources/lab_datasource.dart';
import '../../external/datasources/playback_datasource.dart';
import '../../external/datasources/recording_datasource.dart';
import '../../external/datasources/server_datasource.dart';
import '../../external/datasources/server_process_datasource.dart';
import '../../external/datasources/shorten_url_datasource.dart';
import '../../external/datasources/soundfont_datasource.dart';
import '../../external/datasources/wavetable_synth_datasource.dart';
import '../../external/datasources/transcription_datasource.dart';
import '../../external/interceptors/dio_failure_handling_interceptor.dart';
import '../../external/provider/shorten_url_history_provider.dart';
import '../../external/repositories/audio_repository_impl.dart';
import '../../external/repositories/device_runtime_repository_impl.dart';
import '../../external/repositories/lab_repository_impl.dart';
import '../../external/repositories/server_process_repository_impl.dart';
import '../../external/repositories/server_repository_impl.dart';
import '../../external/repositories/shorten_url_repository_impl.dart';
import '../../external/repositories/transcription_repository_impl.dart';
import 'controllers/app_store.dart';

class AppDependencies {
  static final GetIt _app = GetIt.asNewInstance();

  static void init() {
    _init(_app);
  }

  static void _init(GetIt i) {
    final dio = Dio();

    dio.interceptors.add(DioFailureHandlingInterceptor());

    i.registerSingleton(dio);
    i.registerSingleton(AppStore());

    i.registerFactory(ShortenUrlHistoryProvider.new);

    i.registerFactory(
      () => ShortenUrlDatasource(
        dio,
        i.get(),
      ),
    );

    i.registerFactory(
      () => const DeviceRuntimeDatasource(),
    );

    i.registerFactory<DeviceRuntimeRepository>(
      () => DeviceRuntimeRepositoryImpl(
        i.get(),
      ),
    );

    i.registerFactory<ShortenUrlRepository>(
      () => ShortenUrlRepositoryImpl(i.get()),
    );

    // --

    final transcriberDio = Dio()
      ..interceptors.add(
        DioFailureHandlingInterceptor(
          baseUrl: Environment.transcriberUrl,
          receiveTimeout: const Duration(minutes: 30),
        ),
      );

    i.registerFactory(
      () => TranscriptionDatasource(
        transcriberDio,
        baseUrl: Environment.transcriberUrl,
      ),
    );

    i.registerFactory<TranscriptionRepository>(
      () => TranscriptionRepositoryImpl(i.get()),
    );

    // --

    i.registerFactory(
      () => LabDatasource(transcriberDio, baseUrl: Environment.transcriberUrl),
    );

    i.registerFactory<LabRepository>(() => LabRepositoryImpl(i.get()));

    // --

    i.registerFactory(
      () =>
          ServerDatasource(transcriberDio, baseUrl: Environment.transcriberUrl),
    );

    i.registerFactory<ServerRepository>(() => ServerRepositoryImpl(i.get()));

    // --

    // One owner for the server process the app starts, whichever screen
    // started it, so it can be stopped from any screen and on exit.
    i.registerLazySingleton(
      () => ServerProcessDatasource(
        directory: Environment.transcriberServerDir,
        url: Environment.transcriberUrl,
      ),
    );

    i.registerFactory<ServerProcessRepository>(
      () => ServerProcessRepositoryImpl(i.get()),
    );

    // --

    i.registerFactory(() => RecordingDatasource(transcriberDio));
    i.registerLazySingleton(
      () => SoundFontDatasource(
        rootBundle,
        soundFontKey: AppAssetsResources.fluidR3GmSf2,
      ),
    );
    i.registerFactory(() => const WavetableSynthDatasource());
    i.registerFactory(() => const AudioOutputDatasource());
    i.registerFactory(() => PlaybackDatasource(i.get()));

    i.registerFactory<AudioRepository>(
      () => AudioRepositoryImpl(i.get(), i.get(), i.get(), i.get()),
    );

    // --
  }

  static void restart() {
    _app.reset();
  }

  static T get<T extends Object>({
    dynamic param1,
    dynamic param2,
    String? instanceName,
    Type? type,
  }) => _app.get();

  static void registerSingleton<T extends Object>(T instance) {
    _app.registerSingleton(instance);
  }
}

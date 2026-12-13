import 'package:app_assets/app_assets.dart';
import 'package:dio/dio.dart';
import 'package:feature_custom_file_picker/feature_custom_file_picker.dart';
import 'package:feature_file_picker/feature_file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:get_it/get_it.dart';
import 'package:media_file_picker/media_file_picker.dart';
import 'package:media_playback_components/media_playback_components.dart';
import 'package:music_synth/music_synth.dart';

import '../../domain/environment_settings.dart';
import '../../domain/repositories/audio_repository.dart';
import '../../domain/repositories/device_runtime_repository.dart';
import '../../domain/repositories/lab_repository.dart';
import '../../domain/repositories/server_process_repository.dart';
import '../../domain/repositories/server_repository.dart';
import '../../domain/repositories/shorten_url_repository.dart';
import '../../domain/repositories/transcription_repository.dart';
import '../../external/datasources/device_runtime_datasource.dart';
import '../../external/datasources/lab_datasource.dart';
import '../../external/datasources/recording_datasource.dart';
import '../../external/datasources/server_datasource.dart';
import '../../external/datasources/server_process_datasource.dart';
import '../../external/datasources/shorten_url_datasource.dart';
import '../../external/datasources/transcription_datasource.dart';
import '../../external/interceptors/dio_failure_handling_interceptor.dart';
import '../../external/stores/shorten_url_history_store.dart';
import '../../external/repositories/audio_repository_impl.dart';
import '../../external/repositories/device_runtime_repository_impl.dart';
import '../../external/repositories/lab_repository_impl.dart';
import '../../external/repositories/server_process_repository_impl.dart';
import '../../external/repositories/server_repository_impl.dart';
import '../../external/repositories/shorten_url_repository_impl.dart';
import '../../external/repositories/transcription_repository_impl.dart';
import '../../external/stores/reconnecting_stream_store.dart';
import '../../external/stores/running_server_store.dart';
import '../../external/stores/subscription_store.dart';
import 'app_routes.dart';
import 'controllers/app_store.dart';
import 'extensions/picker_texts_extensions.dart';

class AppDependencies {
  static final GetIt _app = GetIt.asNewInstance();

  static void init() {
    _registerAll(_app);
  }

  static void _registerAll(GetIt i) {
    const environment = EnvironmentSettings();

    i.registerSingleton(environment);

    final dio = Dio();

    dio.interceptors.add(
      DioFailureHandlingInterceptor(baseUrl: environment.baseUrl),
    );

    i.registerSingleton(dio);
    i.registerSingleton(AppStore());

    i.registerLazySingleton(ShortenUrlHistoryStore.new);

    i.registerFactory(
      () => ShortenUrlDatasource(
        dio,
        i.get(),
      ),
    );

    i.registerLazySingleton(AppRoutes.new);

    i.registerLazySingleton(
      () => MediaPlayerController(
        store: MediaPlayerStore(),
        engines: [RecordingMediaEngine(SoLoud.instance)],
      ),
    );

    i.registerLazySingleton<FilePicker>(
      () => CustomFilePicker(
        navigatorKey: i.get<AppRoutes>().navigatorKey,
        texts: (context) {
          return context.filePickerTexts;
        },
        plugins: [
          MediaFilePickerPlugin(
            player: i.get(),
            texts: (context) {
              return context.mediaPreviewTexts;
            },
          ),
        ],
      ),
    );

    i.registerFactory(() => DeviceRuntimeDatasource(i.get()));

    i.registerFactory<DeviceRuntimeRepository>(
      () => DeviceRuntimeRepositoryImpl(
        i.get(),
      ),
    );

    i.registerFactory<ShortenUrlRepository>(
      () => ShortenUrlRepositoryImpl(i.get()),
    );

    final transcriberDio = Dio()
      ..interceptors.add(
        DioFailureHandlingInterceptor(
          baseUrl: environment.transcriberUrl,
          receiveTimeout: const Duration(minutes: 30),
        ),
      );

    i.registerFactory(
      () => TranscriptionDatasource(
        transcriberDio,
        baseUrl: environment.transcriberUrl,
      ),
    );

    i.registerFactory<TranscriptionRepository>(
      () => TranscriptionRepositoryImpl(i.get()),
    );

    i.registerFactory(
      () => LabDatasource(transcriberDio, baseUrl: environment.transcriberUrl),
    );

    i.registerFactory<LabRepository>(() => LabRepositoryImpl(i.get()));

    i.registerFactory(
      () =>
          ServerDatasource(transcriberDio, baseUrl: environment.transcriberUrl),
    );

    i.registerFactory<ServerRepository>(
      () => ServerRepositoryImpl(i.get(), ReconnectingStreamStore()),
    );

    i.registerLazySingleton(RunningServerStore.new);
    i.registerFactory(
      () => ServerProcessDatasource(
        i.get(),
        directory: environment.transcriberServerDir,
        url: environment.transcriberUrl,
      ),
    );

    i.registerFactory<ServerProcessRepository>(
      () => ServerProcessRepositoryImpl(i.get(), SubscriptionStore()),
    );

    i.registerFactory(() => RecordingDatasource(transcriberDio));
    _registerPlayback(i);
  }

  /// One SoundFont worker for the whole app: it parses the SoundFont once.
  static void _registerPlayback(GetIt i) {
    i.registerLazySingleton(
      () => SoundFontSynth(
        loadSoundFont: () => rootBundle.load(AppAssetsResources.fluidR3GmSf2),
      ),
    );
    i.registerFactory(
      () => MusicSynth(i.get<SoundFontSynth>(), const SimpleSynth()),
    );
    i.registerFactory(() => PcmPlayer(const PipeWireAudioOutput()));

    i.registerFactory<AudioRepository>(
      () => AudioRepositoryImpl(i.get(), i.get(), i.get()),
    );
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

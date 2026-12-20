import 'package:dio/dio.dart';

import '../../domain/dto/entities/shortened_url_entity.dart';
import '../../domain/dto/params/shorten_url_params_entity.dart';
import '../dto/models/shortened_url_model.dart';
import '../dto/params/shorten_url_params_model.dart';
import '../stores/shorten_url_history_store.dart';

class ShortenUrlDatasource {
  final Dio dio;
  final ShortenUrlHistoryStore historyStore;

  const ShortenUrlDatasource(
    this.dio,
    this.historyStore,
  );

  Future<ShortenedUrlEntity> shortenUrl(
    ShortenUrlParamsEntity params,
  ) async {
    final response = await dio.post(
      '/alias',
      data: ShortenUrlParamsModel.fromEntity(params).toJson(),
    );

    final model = ShortenedUrlModel.fromJson(response.data);

    historyStore.shortenedUrlCache.insert(0, model);

    return model;
  }

  Future<ShortenedUrlEntity> getShortenedUrlById(int id) async {
    final response = await dio.get('/alias/$id');

    return ShortenedUrlModel.fromJson(response.data);
  }

  Future<List<ShortenedUrlEntity>> getShortenedUrlHistory([
    GetShortenedUrlHistoryParamsEntity? params,
  ]) async {
    final limit = (params ?? const GetShortenedUrlHistoryParamsEntity()).limit;
    final history = historyStore.shortenedUrlCache;

    if (history.length < limit) {
      return history;
    }

    return history.sublist(0, limit);
  }
}

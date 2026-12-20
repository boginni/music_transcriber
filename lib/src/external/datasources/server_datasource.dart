import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../domain/dto/entities/transcription/server_status_entity.dart';
import '../dto/models/transcription/server_status_model.dart';

class ServerDatasource {
  final Dio dio;
  final String baseUrl;

  const ServerDatasource(this.dio, {required this.baseUrl});

  Future<void> unloadModels() async {
    await dio.post('/gpu/unload');
  }

  Future<void> cancelTask() async {
    await dio.post('/task/cancel');
  }

  Stream<ServerStatusEntity> watchStatus() async* {
    final url = Uri.parse(baseUrl).replace(
      scheme: baseUrl.startsWith('https') ? 'wss' : 'ws',
      path: '/ws/status',
    );
    final socket = WebSocketChannel.connect(url);

    await socket.ready;

    try {
      await for (final message in socket.stream) {
        yield ServerStatusModel.fromJson(
          jsonDecode(message as String) as Map<String, dynamic>,
        );
      }
    } finally {
      await socket.sink.close();
    }
  }
}

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../audio/wav_decoder.dart';

/// Recordings the transcription server serves (mix, separated stems).
class RecordingDatasource {
  final Dio dio;

  const RecordingDatasource(this.dio);

  Future<Int16List> load(String url) async {
    final response = await dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    return compute(_decode, Uint8List.fromList(response.data!));
  }

  static Int16List _decode(Uint8List bytes) => decodeWav(bytes);
}

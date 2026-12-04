import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dart_melty_soundfont/soundfont.dart';
import 'package:flutter/services.dart';

import '../../domain/dto/entities/transcription/synth_instrument_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../domain/repositories/audio_repository.dart';
import '../audio/soundfont_renderer.dart';

// Parsing the SoundFont takes seconds and it is large, so one worker isolate
// loads it once and renders every part; keep this datasource a singleton.
class SoundFontDatasource {
  SoundFontDatasource(this.bundle, {required this.soundFontKey});

  final AssetBundle bundle;
  final String soundFontKey;

  Future<_Worker>? _worker;

  Future<List<SynthInstrumentEntity>> instruments() async {
    final worker = await (_worker ??= _start());
    return [
      for (final (program, name, percussion) in worker.presets)
        SynthInstrumentEntity(
          program: program,
          name: name,
          percussion: percussion,
        ),
    ];
  }

  Future<Int16List> synthesize(SynthesizeParamsEntity params) async {
    final worker = await (_worker ??= _start());
    final reply = ReceivePort();
    worker.requests.send((
      TransferableTypedData.fromList([params.notes]),
      params.program,
      params.percussion,
      reply.sendPort,
    ));
    final answer = await reply.first;
    reply.close();
    if (answer is TransferableTypedData) {
      return answer.materialize().asInt16List();
    }
    throw StateError('$answer');
  }

  Future<_Worker> _start() async {
    try {
      final data = await bundle.load(soundFontKey);
      final ready = ReceivePort();
      await Isolate.spawn(_main, (
        ready.sendPort,
        TransferableTypedData.fromList([data.buffer.asUint8List()]),
      ));
      final answer = await ready.first;
      ready.close();
      if (answer case (
        final SendPort requests,
        final List<(int, String, bool)> p,
      )) {
        return _Worker(requests, p);
      }
      throw StateError('$answer');
    } catch (_) {
      _worker = null;
      rethrow;
    }
  }

  static void _main((SendPort, TransferableTypedData) args) {
    final (ready, bytes) = args;
    final SoundFontRenderer renderer;
    try {
      renderer = SoundFontRenderer(
        SoundFont.fromByteData(bytes.materialize().asByteData()),
        sampleRate: AudioRepository.sampleRate,
      );
    } catch (e) {
      ready.send('Could not read the SoundFont: $e');
      return;
    }
    final requests = ReceivePort();
    ready.send((requests.sendPort, renderer.presets));
    requests.listen((message) {
      final (
        TransferableTypedData notes,
        int program,
        bool percussion,
        SendPort reply,
      ) = message as (TransferableTypedData, int, bool, SendPort);
      try {
        final pcm = renderer.render(
          notes.materialize().asFloat64List(),
          program,
          percussion: percussion,
        );
        reply.send(TransferableTypedData.fromList([pcm]));
      } catch (e) {
        reply.send('$e');
      }
    });
  }
}

class _Worker {
  const _Worker(this.requests, this.presets);

  final SendPort requests;
  final List<(int, String, bool)> presets;
}

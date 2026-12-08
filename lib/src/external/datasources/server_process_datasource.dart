import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../domain/dto/entities/transcription/server_process_phase_enum.dart';

class ServerProcessDatasource {
  final String directory;
  final String url;

  ServerProcessDatasource({required this.directory, required this.url});

  static const _logLines = 40;
  static const _ready = 'Application startup complete';
  static const _stopTimeout = Duration(seconds: 8);

  final _changes = StreamController<ServerProcessEntity>.broadcast();
  final _log = <String>[];
  Process? _process;
  bool _stopping = false;
  ServerProcessEntity _current = const ServerProcessEntity(
    phase: ServerProcessPhaseEnum.stopped,
  );

  ServerProcessEntity get current => _current;

  Stream<ServerProcessEntity> get changes => _changes.stream;

  Future<void> start() async {
    if (_process != null) {
      return;
    }
    final uri = Uri.parse(url);
    _log.clear();
    _set(const ServerProcessEntity(phase: ServerProcessPhaseEnum.starting));
    final Process process;
    try {
      // setsid gives uv and uvicorn their own process group, so stopping
      // reaches all of them.
      process = await Process.start(
        'setsid',
        [
          'uv',
          'run',
          'uvicorn',
          'transcriber.api:app',
          '--host',
          uri.host,
          '--port',
          '${uri.port}',
        ],
        workingDirectory: Directory(directory).absolute.path,
        environment: {
          'TRANSCRIBER_PARENT_PID': '$pid',
          'PYTHONUNBUFFERED': '1',
        },
      );
    } catch (_) {
      _set(const ServerProcessEntity(phase: ServerProcessPhaseEnum.stopped));
      rethrow;
    }
    _process = process;
    for (final output in [process.stdout, process.stderr]) {
      output
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_onLine);
    }
    unawaited(process.exitCode.then((code) => _onExit(process, code)));
  }

  Future<void> stop() async {
    final process = _process;
    if (process == null) {
      return;
    }
    _stopping = true;
    _set(const ServerProcessEntity(phase: ServerProcessPhaseEnum.stopping));
    await _signalGroup(process, 'TERM');
    await process.exitCode.timeout(
      _stopTimeout,
      onTimeout: () async {
        await _signalGroup(process, 'KILL');
        return process.exitCode;
      },
    );
  }

  Future<void> _signalGroup(Process process, String signal) =>
      Process.run('kill', ['-$signal', '--', '-${process.pid}']);

  void _onLine(String line) {
    _log.add(line);
    if (_log.length > _logLines) {
      _log.removeAt(0);
    }
    if (line.contains(_ready) &&
        _current.phase == ServerProcessPhaseEnum.starting) {
      _set(const ServerProcessEntity(phase: ServerProcessPhaseEnum.running));
    }
  }

  void _onExit(Process process, int code) {
    if (_process != process) {
      return;
    }
    _process = null;
    final expected = _stopping;
    _stopping = false;
    _set(
      expected
          ? const ServerProcessEntity(phase: ServerProcessPhaseEnum.stopped)
          : ServerProcessEntity(
              phase: ServerProcessPhaseEnum.exited,
              exitCode: code,
              log: List.unmodifiable(_log),
            ),
    );
  }

  void _set(ServerProcessEntity value) {
    _current = value;
    _changes.add(value);
  }
}

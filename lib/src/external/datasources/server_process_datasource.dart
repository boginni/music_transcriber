import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../domain/dto/entities/transcription/server_process_phase_enum.dart';
import '../stores/running_server_store.dart';

const _keptLogLines = 40;
const _readyLine = 'Application startup complete';
const _stopTimeout = Duration(seconds: 8);

class ServerProcessDatasource {
  final RunningServerStore store;
  final String directory;
  final String url;

  const ServerProcessDatasource(
    this.store, {
    required this.directory,
    required this.url,
  });

  Future<void> start() async {
    if (store.process != null) {
      return;
    }

    store.log.clear();
    _publishProcess(
      const ServerProcessEntity(
        phase: ServerProcessPhaseEnum.starting,
      ),
    );

    final Process process;

    try {
      process = await _launchServer();
    } catch (_) {
      _publishProcess(
        const ServerProcessEntity(
          phase: ServerProcessPhaseEnum.stopped,
        ),
      );
      rethrow;
    }

    store.process = process;

    for (final output in [process.stdout, process.stderr]) {
      output
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_onLine);
    }

    unawaited(process.exitCode.then((code) => _onExit(process, code)));
  }

  Future<void> stop() async {
    final process = store.process;

    if (process == null) {
      return;
    }

    store.isStopping = true;
    _publishProcess(
      const ServerProcessEntity(
        phase: ServerProcessPhaseEnum.stopping,
      ),
    );
    await _signalGroup(process, 'TERM');
    await process.exitCode.timeout(
      _stopTimeout,
      onTimeout: () async {
        await _signalGroup(process, 'KILL');

        return process.exitCode;
      },
    );
  }

  /// QUIRK: `setsid` groups uv and uvicorn, so stopping reaches both.
  Future<Process> _launchServer() {
    final uri = Uri.parse(url);

    return Process.start(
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
  }

  Future<void> _signalGroup(Process process, String signal) =>
      Process.run('kill', ['-$signal', '--', '-${process.pid}']);

  void _publishProcess(ServerProcessEntity process) {
    store.current = process;
    store.changes.add(process);
  }

  void _onLine(String line) {
    store.log.add(line);

    if (store.log.length > _keptLogLines) {
      store.log.removeAt(0);
    }

    final isReady = line.contains(_readyLine);
    final isStarting = store.current.phase == ServerProcessPhaseEnum.starting;

    if (isReady && isStarting) {
      _publishProcess(
        const ServerProcessEntity(
          phase: ServerProcessPhaseEnum.running,
        ),
      );
    }
  }

  void _onExit(Process process, int code) {
    if (store.process != process) {
      return;
    }

    store.process = null;

    final wasExpected = store.isStopping;

    store.isStopping = false;
    _publishProcess(
      wasExpected
          ? const ServerProcessEntity(phase: ServerProcessPhaseEnum.stopped)
          : ServerProcessEntity(
              phase: ServerProcessPhaseEnum.exited,
              exitCode: code,
              log: List.unmodifiable(store.log),
            ),
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../domain/dto/entities/transcription/server_process_phase_enum.dart';
import '../stores/running_server_store.dart';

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

    store.clearLog();
    store.current = const ServerProcessEntity(
      phase: ServerProcessPhaseEnum.starting,
    );

    final Process process;

    try {
      process = await _launchServer();
    } catch (_) {
      store.current = const ServerProcessEntity(
        phase: ServerProcessPhaseEnum.stopped,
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

    store.stopping = true;
    store.current = const ServerProcessEntity(
      phase: ServerProcessPhaseEnum.stopping,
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

  /// `setsid` gives uv and uvicorn their own process group, so stopping
  /// reaches all of them.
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

  void _onLine(String line) {
    store.addLogLine(line);

    if (line.contains(_readyLine) &&
        store.current.phase == ServerProcessPhaseEnum.starting) {
      store.current = const ServerProcessEntity(
        phase: ServerProcessPhaseEnum.running,
      );
    }
  }

  void _onExit(Process process, int code) {
    if (store.process != process) {
      return;
    }

    store.process = null;

    final expected = store.stopping;

    store.stopping = false;
    store.current = expected
        ? const ServerProcessEntity(phase: ServerProcessPhaseEnum.stopped)
        : ServerProcessEntity(
            phase: ServerProcessPhaseEnum.exited,
            exitCode: code,
            log: store.log,
          );
  }
}

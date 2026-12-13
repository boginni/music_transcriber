import 'dart:async';
import 'dart:io';

import '../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../domain/dto/entities/transcription/server_process_phase_enum.dart';

const _keptLogLines = 40;

/// The server process the app started, if any. There is one for the whole
/// app, whichever screen started it, so it can be stopped from any screen and
/// on exit.
class RunningServerStore {
  final _changes = StreamController<ServerProcessEntity>.broadcast();
  final _log = <String>[];

  Process? process;
  bool stopping = false;

  ServerProcessEntity _current = const ServerProcessEntity(
    phase: ServerProcessPhaseEnum.stopped,
  );

  ServerProcessEntity get current => _current;

  set current(ServerProcessEntity value) {
    _current = value;
    _changes.add(value);
  }

  Stream<ServerProcessEntity> get changes => _changes.stream;

  List<String> get log => List.unmodifiable(_log);

  void addLogLine(String line) {
    _log.add(line);

    if (_log.length > _keptLogLines) {
      _log.removeAt(0);
    }
  }

  void clearLog() => _log.clear();
}

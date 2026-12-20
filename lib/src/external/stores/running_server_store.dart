import 'dart:async';
import 'dart:io';

import '../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../domain/dto/entities/transcription/server_process_phase_enum.dart';

/// The server [Process] the app started, one for every screen.
///
/// QUIRK: there is one for the whole app, whichever screen started it, so it
/// can be stopped from any screen and on exit.
class RunningServerStore {
  final changes = StreamController<ServerProcessEntity>.broadcast();
  final log = <String>[];

  Process? process;
  bool isStopping = false;

  ServerProcessEntity current = const ServerProcessEntity(
    phase: ServerProcessPhaseEnum.stopped,
  );
}

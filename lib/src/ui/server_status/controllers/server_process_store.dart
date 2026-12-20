import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/server_process_entity.dart';

class ServerProcessStore extends ChangeNotifier
    implements ValueListenable<ServerProcessStoreState> {
  ServerProcessStoreState _state = ServerProcessStoreState.initial();

  StreamSubscription<ServerProcessEntity>? subscription;

  ServerProcessStoreState get state => _state;

  set state(ServerProcessStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  ServerProcessStoreState get value => _state;
}

sealed class ServerProcessStoreState {
  const ServerProcessStoreState();

  factory ServerProcessStoreState.initial() = ServerProcessStoreInitialState;

  factory ServerProcessStoreState.stopped() = ServerProcessStoreStoppedState;

  factory ServerProcessStoreState.starting() = ServerProcessStoreStartingState;

  factory ServerProcessStoreState.running() = ServerProcessStoreRunningState;

  factory ServerProcessStoreState.stopping() = ServerProcessStoreStoppingState;

  factory ServerProcessStoreState.exited(int code, List<String> log) =
      ServerProcessStoreExitedState;
}

class ServerProcessStoreInitialState extends ServerProcessStoreState {
  const ServerProcessStoreInitialState();
}

sealed class ServerProcessStoreSuccessState extends ServerProcessStoreState {
  const ServerProcessStoreSuccessState();
}

class ServerProcessStoreStoppedState extends ServerProcessStoreSuccessState {
  const ServerProcessStoreStoppedState();
}

class ServerProcessStoreStartingState extends ServerProcessStoreSuccessState {
  const ServerProcessStoreStartingState();
}

class ServerProcessStoreRunningState extends ServerProcessStoreSuccessState {
  const ServerProcessStoreRunningState();
}

class ServerProcessStoreStoppingState extends ServerProcessStoreSuccessState {
  const ServerProcessStoreStoppingState();
}

class ServerProcessStoreExitedState extends ServerProcessStoreSuccessState {
  const ServerProcessStoreExitedState(this.code, this.log);

  final int code;
  final List<String> log;
}

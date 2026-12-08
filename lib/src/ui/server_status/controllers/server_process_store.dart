import 'package:flutter/foundation.dart';

class ServerProcessStore extends ChangeNotifier
    implements ValueListenable<ServerProcessStoreState> {
  ServerProcessStoreState _state = ServerProcessStoreState.initial();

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

class ServerProcessStoreStoppedState extends ServerProcessStoreState {
  const ServerProcessStoreStoppedState();
}

class ServerProcessStoreStartingState extends ServerProcessStoreState {
  const ServerProcessStoreStartingState();
}

class ServerProcessStoreRunningState extends ServerProcessStoreState {
  const ServerProcessStoreRunningState();
}

class ServerProcessStoreStoppingState extends ServerProcessStoreState {
  const ServerProcessStoreStoppingState();
}

class ServerProcessStoreExitedState extends ServerProcessStoreState {
  const ServerProcessStoreExitedState(this.code, this.log);

  final int code;
  final List<String> log;
}

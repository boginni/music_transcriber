import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';

class ServerStatusStore extends ChangeNotifier
    implements ValueListenable<ServerStatusStoreState> {
  ServerStatusStoreState _state = ServerStatusStoreState.offline();

  ServerStatusStoreState get state => _state;

  set state(ServerStatusStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  ServerStatusStoreState get value => _state;
}

sealed class ServerStatusStoreState {
  const ServerStatusStoreState();

  factory ServerStatusStoreState.offline() = ServerStatusStoreOfflineState;

  factory ServerStatusStoreState.online(ServerStatusEntity status) =
      ServerStatusStoreOnlineState;

  ServerStatusEntity? get status => switch (this) {
    ServerStatusStoreOnlineState(:final status) => status,
    ServerStatusStoreOfflineState() => null,
  };
}

class ServerStatusStoreOfflineState extends ServerStatusStoreState {
  const ServerStatusStoreOfflineState();
}

class ServerStatusStoreOnlineState extends ServerStatusStoreState {
  const ServerStatusStoreOnlineState(this.status);

  @override
  final ServerStatusEntity status;
}

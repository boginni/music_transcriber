import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';

/// The transcription server's GPU and progress, live.
class ServerStatusStore extends ChangeNotifier {
  ServerStatusEntity? _status;

  /// null: not connected (the server isn't running).
  ServerStatusEntity? get status => _status;

  bool get connected => _status != null;

  set status(ServerStatusEntity? value) {
    _status = value;
    notifyListeners();
  }
}

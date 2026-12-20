import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';

class ServerStatusStore extends ChangeNotifier
    implements ValueListenable<ServerStatusStore> {
  ServerStatusEntity? _status;

  StreamSubscription<ServerStatusEntity?>? subscription;

  @override
  ServerStatusStore get value => this;

  ServerStatusEntity? get status => _status;

  set status(ServerStatusEntity? value) {
    _status = value;
    notifyListeners();
  }
}

import 'dart:async';

import '../../../domain/repositories/transcription_repository.dart';
import 'server_status_store.dart';

/// Keeps [store] connected to the server's status socket, reconnecting while
/// the server is down.
class ServerStatusController {
  ServerStatusController(
    this.repository, {
    required this.store,
    this.retryAfter = const Duration(seconds: 3),
  });

  final TranscriptionRepository repository;
  final ServerStatusStore store;
  final Duration retryAfter;

  StreamSubscription<void>? _subscription;
  Timer? _retry;
  bool _disposed = false;

  void connect() {
    if (_disposed || _subscription != null) {
      return;
    }
    _subscription = repository.watchStatus().listen(
      (status) => store.status = status,
      onError: (Object _) => _lost(),
      onDone: _lost,
      cancelOnError: true,
    );
  }

  void _lost() {
    _subscription = null;
    store.status = null;
    if (!_disposed) {
      _retry = Timer(retryAfter, connect);
    }
  }

  /// Frees the GPU memory the server's models hold (the live status shows
  /// the result; a failure, e.g. busy, just leaves them loaded).
  Future<void> freeGpu() async {
    await repository.unloadModels();
  }

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}

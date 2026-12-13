import 'dart:async';

/// Listens to a stream that can drop, such as a socket. When it does, the
/// listener gets null and the stream is opened again after [retryAfter].
class ReconnectingStreamStore<T extends Object> {
  ReconnectingStreamStore({this.retryAfter = const Duration(seconds: 3)});

  final Duration retryAfter;

  StreamSubscription<T>? _subscription;
  Timer? _retry;
  bool _watching = false;

  void start(Stream<T> Function() openStream, void Function(T? value) onValue) {
    _watching = true;
    _listenAgain(openStream, onValue);
  }

  void stop() {
    _watching = false;
    _retry?.cancel();
    _retry = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  void _listenAgain(
    Stream<T> Function() openStream,
    void Function(T? value) onValue,
  ) {
    if (!_watching || _subscription != null) {
      return;
    }

    void onLost() {
      _subscription = null;
      onValue(null);

      if (_watching) {
        _retry = Timer(retryAfter, () => _listenAgain(openStream, onValue));
      }
    }

    _subscription = openStream().listen(
      onValue,
      onError: (Object _) => onLost(),
      onDone: onLost,
      cancelOnError: true,
    );
  }
}

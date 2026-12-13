import 'dart:async';

class SubscriptionStore<T> {
  StreamSubscription<T>? _subscription;

  void listen(Stream<T> stream, void Function(T value) onValue) {
    cancel();
    _subscription = stream.listen(onValue);
  }

  void cancel() {
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}

import 'dart:async';
import 'dart:developer' as developer;

import 'package:just_signals/just_signals.dart';

/// Reads something now and then on a timer, and publishes it on [value].
///
/// `null` means "no reading yet" or "not available on this device". An equal
/// reading does not notify, so give readings value equality.
class PollingStore<T> {
  PollingStore({
    required this._read,
    required this.interval,
    required this._name,
  });

  final Future<T?> Function() _read;
  final Duration interval;

  /// What is read, for the log when a read fails.
  final String _name;

  final Signal<T?> value = Signal<T?>(null);

  Timer? _timer;
  bool _disposed = false;

  /// Reads now, then again every [interval]. Calling it twice does nothing.
  void start() {
    if (_timer != null || _disposed) return;
    refresh();
    _timer = Timer.periodic(interval, (_) => refresh());
  }

  Future<void> refresh() async {
    try {
      final next = await _read();
      if (!_disposed) value.value = next;
    } catch (error, stackTrace) {
      developer.log(
        'Failed to read the $_name',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Whether the timer is running.
  bool get isRunning => _timer != null;

  /// Stops reading and keeps the last value. [start] picks it up again.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _disposed = true;
    stop();
    value.dispose();
  }
}

import 'dart:async';
import 'dart:developer' as developer;

import 'package:just_signals/just_signals.dart';

import 'battery_reader.dart';
import 'battery_reading.dart';

export 'battery_reading.dart';

/// Reads the battery once; `null` where the device has no battery data.
typedef BatteryReader = Future<BatteryReading?> Function();

/// Polls the battery and publishes each reading on [reading].
///
/// `null` means "no reading yet" or "not available on this device".
/// Because [BatteryReading] has value equality, an unchanged reading does not
/// rebuild anything.
class BatteryStore {
  BatteryStore({
    BatteryReader? read,
    this.interval = const Duration(seconds: 5),
  }) : _read = read ?? readDeviceBattery;

  final BatteryReader _read;
  final Duration interval;

  final Signal<BatteryReading?> reading = Signal<BatteryReading?>(null);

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
      if (!_disposed) reading.value = next;
    } catch (error, stackTrace) {
      developer.log(
        'Failed to read the battery',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    reading.dispose();
  }
}

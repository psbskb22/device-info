import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:just_signals/just_signals.dart';

/// One reading of the battery, as the home screen shows it.
@immutable
class BatteryReading {
  const BatteryReading({
    required this.level,
    this.health,
    this.voltageMv,
    this.isCharging,
    this.chargeMah,
  });

  /// Reads the map `MainActivity` sends over [batteryChannel].
  factory BatteryReading.fromChannel(Map<String, Object?> info) {
    final chargeCounterUah = info['chargeCounterUah'] as int?;
    return BatteryReading(
      level: info['level'] as int? ?? 0,
      health: info['health'] as String?,
      voltageMv: info['voltageMv'] as int?,
      isCharging: info['isCharging'] as bool?,
      chargeMah: chargeCounterUah == null ? null : chargeCounterUah ~/ 1000,
    );
  }

  /// Charge level, 0–100.
  final int level;

  /// Android's battery health, as an id such as `good` or `over_voltage`.
  final String? health;
  final int? voltageMv;
  final bool? isCharging;

  /// Charge left in the battery, in mAh.
  final int? chargeMah;

  @override
  bool operator ==(Object other) =>
      other is BatteryReading &&
      other.level == level &&
      other.health == health &&
      other.voltageMv == voltageMv &&
      other.isCharging == isCharging &&
      other.chargeMah == chargeMah;

  @override
  int get hashCode =>
      Object.hash(level, health, voltageMv, isCharging, chargeMah);
}

/// Reads the battery once; `null` where the platform has no battery data.
typedef BatteryReader = Future<BatteryReading?> Function();

/// Polls the battery and publishes each reading on [reading].
///
/// `null` means "no reading yet" or "not available on this platform".
/// Because [BatteryReading] has value equality, an unchanged reading does not
/// rebuild anything.
class BatteryStore {
  BatteryStore({
    BatteryReader? read,
    this.interval = const Duration(seconds: 5),
  }) : _read = read ?? readPlatformBattery;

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

/// The app's own battery channel, answered by `MainActivity.kt`.
const batteryChannel = MethodChannel('com.psbskb.deviceinfo/battery');

/// Reads the battery on Android through [batteryChannel]. Other platforms
/// have no reader yet and get `null`.
Future<BatteryReading?> readPlatformBattery() async {
  if (kIsWeb || !Platform.isAndroid) return null;
  final info =
      await batteryChannel.invokeMapMethod<String, Object?>('getBatteryInfo');
  return info == null ? null : BatteryReading.fromChannel(info);
}

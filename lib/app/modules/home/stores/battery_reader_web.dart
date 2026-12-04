import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'battery_reading.dart';

@JS('navigator')
external JSObject get _navigator;

/// The browser's `BatteryManager`.
extension type _BatteryManager._(JSObject _) implements JSObject {
  /// 0.0–1.0.
  external double get level;
  external bool get charging;
}

/// Reads the battery through the browser's Battery Status API
/// (`navigator.getBattery()`). Chromium browsers have it; Firefox and Safari
/// do not, and there the result is `null`.
Future<BatteryReading?> readDeviceBattery() async {
  if (!_navigator.has('getBattery')) return null;
  try {
    final battery = await _navigator
        .callMethod<JSPromise<_BatteryManager>>('getBattery'.toJS)
        .toDart;
    // The API says "charging" when full and plugged in, and on PCs with no
    // battery; leave it out at 100% so neither shows as charging.
    final full = battery.level >= 1;
    return BatteryReading(
      level: (battery.level * 100).round(),
      isCharging: battery.charging && full ? null : battery.charging,
    );
  } catch (_) {
    // Blocked by a permissions policy, for example.
    return null;
  }
}

import 'package:flutter/services.dart';

import 'battery_reading.dart';

/// The app's own battery channel. Each platform answers `getBatteryInfo` in
/// its runner:
///
/// - Android: `android/app/src/main/kotlin/.../MainActivity.kt`
/// - iOS: `ios/Runner/AppDelegate.swift`
/// - macOS: `macos/Runner/MainFlutterWindow.swift`
/// - Windows: `windows/runner/flutter_window.cpp`
/// - Linux: `linux/runner/my_application.cc`
const batteryChannel = MethodChannel('com.psbskb.deviceinfo/battery');

/// Reads the battery through [batteryChannel]. `null` when the device has no
/// battery, or the platform has no handler.
Future<BatteryReading?> readDeviceBattery() async {
  try {
    final info = await batteryChannel.invokeMapMethod<String, Object?>(
      'getBatteryInfo',
    );
    return info == null ? null : BatteryReading.fromChannel(info);
  } on MissingPluginException {
    return null;
  }
}

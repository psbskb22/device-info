import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'usage.dart';

/// The app's own usage channel. Each platform answers `getUsage` in its
/// runner:
///
/// - Android: `android/app/src/main/kotlin/.../UsageReader.kt`
/// - iOS: `ios/Runner/AppDelegate.swift`
/// - macOS: `macos/Runner/MainFlutterWindow.swift`
/// - Windows: `windows/runner/usage_reader.cpp`
/// - Linux: `linux/runner/usage_reader.cc`
const usageChannel = MethodChannel('com.psbskb.deviceinfo/usage');

/// How many cores the device has.
int? get processorCount => Platform.numberOfProcessors;

/// Reads the usage counters through [usageChannel]. An empty sample when the
/// platform has no handler.
Future<UsageSample?> readUsageSample() async {
  try {
    final info = await usageChannel.invokeMapMethod<String, Object?>(
      'getUsage',
    );
    return info == null ? const UsageSample() : UsageSample.fromChannel(info);
  } on MissingPluginException {
    return const UsageSample();
  }
}

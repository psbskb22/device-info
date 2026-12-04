import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether Android will give the app the Wi-Fi name and BSSID.
enum WifiAccess {
  /// Only Android asks; elsewhere there is nothing to allow.
  notNeeded,
  granted,

  /// Allowed, but location is turned off, so Android still hides them.
  locationOff,

  /// Only approximate location was allowed; Android needs precise.
  approximate,
  denied,

  /// Denied for good ("Don't allow" twice, or "Don't ask again"): only the
  /// app's settings can change it.
  permanentlyDenied;

  /// Whether the Wi-Fi name and BSSID can be read now.
  bool get canReadWifi => this == notNeeded || this == granted;
}

/// Asks Android for the location access it wants before it shares the Wi-Fi
/// name and BSSID. The app's MainActivity answers on [channel].
class WifiAccessApi {
  @visibleForTesting
  static const channel = MethodChannel('com.psbskb.deviceinfo/wifi_access');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<WifiAccess> status() => _ask('status');

  /// Shows Android's location permission dialog and returns the outcome.
  static Future<WifiAccess> request() => _ask('request');

  static Future<void> openAppSettings() =>
      channel.invokeMethod<void>('openAppSettings');

  static Future<void> openLocationSettings() =>
      channel.invokeMethod<void>('openLocationSettings');

  static Future<WifiAccess> _ask(String method) async {
    if (!_isAndroid) return WifiAccess.notNeeded;
    try {
      final name = await channel.invokeMethod<String>(method);
      return WifiAccess.values.asNameMap()[name] ?? WifiAccess.denied;
    } on PlatformException {
      // A request is already open, for example.
      return WifiAccess.denied;
    }
  }
}

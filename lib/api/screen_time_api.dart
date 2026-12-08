import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether Android shares how long each app was used.
enum ScreenTimeAccess {
  /// Only Android has this; elsewhere there is nothing to show.
  notSupported,
  granted,

  /// "Usage access" is off for the app in the system settings.
  denied,
}

/// How long one app has been on screen today.
@immutable
class AppScreenTime {
  const AppScreenTime({
    required this.package,
    required this.name,
    required this.time,
  });

  /// Reads one of the maps the activity sends for `getToday`: `package`,
  /// `name` and `foregroundMs`. `null` when it has no name or time.
  static AppScreenTime? fromChannel(Map<Object?, Object?> info) {
    final package = info['package'] as String?;
    final name = info['name'] as String?;
    final ms = info['foregroundMs'] as int?;
    if (package == null || name == null || ms == null || ms <= 0) return null;
    return AppScreenTime(
      package: package,
      name: name,
      time: Duration(milliseconds: ms),
    );
  }

  /// The app's id, such as `com.android.chrome`.
  final String package;
  final String name;
  final Duration time;
}

/// Reads today's screen time per app on Android, once the person has turned
/// on usage access. The app's MainActivity answers on [channel]; the figures
/// never leave the device.
class ScreenTimeApi {
  @visibleForTesting
  static const channel = MethodChannel('com.psbskb.deviceinfo/screen_time');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<ScreenTimeAccess> status() async {
    if (!_isAndroid) return ScreenTimeAccess.notSupported;
    try {
      final name = await channel.invokeMethod<String>('status');
      return name == 'granted'
          ? ScreenTimeAccess.granted
          : ScreenTimeAccess.denied;
    } on PlatformException {
      return ScreenTimeAccess.denied;
    } on MissingPluginException {
      return ScreenTimeAccess.notSupported;
    }
  }

  /// Opens Android's "usage access" settings, where the person allows it.
  static Future<void> openSettings() =>
      channel.invokeMethod<void>('openSettings');

  /// The apps used since midnight, longest first. Empty without access.
  static Future<List<AppScreenTime>> today() async {
    if (!_isAndroid) return const [];
    try {
      final apps = await channel.invokeListMethod<Object?>('getToday');
      return [
        for (final app in apps ?? const <Object?>[])
          if (app is Map) ?AppScreenTime.fromChannel(app),
      ]..sort((a, b) => b.time.compareTo(a.time));
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }
}

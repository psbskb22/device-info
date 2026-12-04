import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';

/// Reads the Wi-Fi details through network_info_plus, as label → value maps
/// for the network page. Missing values are `null`.
class NetworkInfoApi {
  static const _notSupported = 'Not supported';

  /// What Android reports as the BSSID without the location permission.
  static const _hiddenBssid = '02:00:00:00:00:00';

  static Future<Map<String, Object?>> getNetworkInfo() async {
    final info = NetworkInfo();
    // iOS only names the network with location access and an entitlement.
    final fallback = !kIsWeb && Platform.isIOS ? _notSupported : null;
    final bssid = await _read('Wi-Fi BSSID', info.getWifiBSSID);

    return {
      'Connection status': 'Unknown',
      'Wi-Fi name':
          unquote(await _read('Wi-Fi name', info.getWifiName)) ?? fallback,
      'Wi-Fi BSSID': (bssid == _hiddenBssid ? null : bssid) ?? fallback,
      'IPv4 address': await _read('IPv4 address', info.getWifiIP),
      'IPv6 address': await _read('IPv6 address', info.getWifiIPv6),
      'Gateway': await _read('gateway', info.getWifiGatewayIP),
      'Broadcast address': await _read(
        'broadcast address',
        info.getWifiBroadcast,
      ),
      'Subnet mask': await _read('subnet mask', info.getWifiSubmask),
    };
  }

  /// Android wraps the network name in quotes; this takes them off.
  @visibleForTesting
  static String? unquote(String? name) =>
      name != null &&
          name.length >= 2 &&
          name.startsWith('"') &&
          name.endsWith('"')
      ? name.substring(1, name.length - 1)
      : name;

  static Future<String?> _read(
    String what,
    Future<String?> Function() read,
  ) async {
    // Browsers do not expose Wi-Fi details.
    if (kIsWeb) return _notSupported;
    try {
      return await read();
    } on PlatformException catch (e) {
      developer.log('Failed to read the $what', error: e);
      return null;
    }
  }
}

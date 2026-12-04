import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';

class NetworkInfoApi {
  static Future<Map<String, dynamic>> getNetworkInfo() async {
    const connectionStatus = 'Unknown';
    final networkInfo = NetworkInfo();

    String? wifiName,
        wifiBSSID,
        wifiIPv4,
        wifiIPv6,
        wifiGatewayIP,
        wifiBroadcast,
        wifiSubmask;

    try {
      if (!kIsWeb && Platform.isIOS) {
        wifiName = (await networkInfo.getWifiName()) ?? 'Not Supported';
      } else if (kIsWeb) {
        wifiName = 'Not Supported';
      } else {
        wifiName = await networkInfo.getWifiName();
      }
    } on PlatformException catch (e) {
      developer.log('Failed to get Wifi Name', error: e);
      wifiName = 'Failed to get Wifi Name';
    }

    try {
      if (!kIsWeb && Platform.isIOS) {
        wifiBSSID = (await networkInfo.getWifiBSSID()) ?? 'Not Supported';
      } else if (kIsWeb) {
        wifiBSSID = 'Not Supported';
      } else {
        wifiBSSID = await networkInfo.getWifiBSSID();
      }
    } on PlatformException catch (e) {
      developer.log('Failed to get Wifi BSSID', error: e);
      wifiBSSID = 'Failed to get Wifi BSSID';
    }

    try {
      if (kIsWeb) {
        wifiIPv4 = 'Not Supported';
      } else {
        wifiIPv4 = await networkInfo.getWifiIP();
      }
    } on PlatformException catch (e) {
      developer.log('Failed to get Wifi IPv4', error: e);
      wifiIPv4 = 'Failed to get Wifi IPv4';
    }

    try {
      if (kIsWeb) {
        wifiIPv6 = 'Not Supported';
      } else {
        wifiIPv6 = await networkInfo.getWifiIPv6();
      }
    } on PlatformException catch (e) {
      developer.log('Failed to get Wifi IPv6', error: e);
      wifiIPv6 = 'Failed to get Wifi IPv6';
    }

    try {
      if (kIsWeb) {
        wifiSubmask = 'Not Supported';
      } else {
        wifiSubmask = await networkInfo.getWifiSubmask();
      }
    } on PlatformException catch (e) {
      developer.log('Failed to get Wifi submask', error: e);
      wifiSubmask = 'Failed to get Wifi submask';
    }

    try {
      if (kIsWeb) {
        wifiBroadcast = 'Not Supported';
      } else {
        wifiBroadcast = await networkInfo.getWifiBroadcast();
      }
    } on PlatformException catch (e) {
      developer.log('Failed to get Wifi broadcast', error: e);
      wifiBroadcast = 'Failed to get Wifi broadcast';
    }

    try {
      if (kIsWeb) {
        wifiGatewayIP = 'Not Supported';
      } else {
        wifiGatewayIP = await networkInfo.getWifiGatewayIP();
      }
    } on PlatformException catch (e) {
      developer.log('Failed to get Wifi gateway address', error: e);
      wifiGatewayIP = 'Failed to get Wifi gateway address';
    }

    return {
      'connectionStatus': connectionStatus,
      'wifiName': wifiName,
      'wifiBSSID': wifiBSSID,
      'wifiIPv4': wifiIPv4,
      'wifiIPv6': wifiIPv6,
      'wifiGatewayIP': wifiGatewayIP,
      'wifiBroadcast': wifiBroadcast,
      'wifiSubmask': wifiSubmask,
    };
  }
}

import 'dart:ui' show PlatformDispatcher;

import 'package:device_info/app/common/functions/info_format.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

import 'platform_indentify.dart';

/// Reads the device through device_info_plus, as label → value maps for the
/// info pages. Labels are as shown; [formatInfoValue] formats the values.
class DeviceInfoApi {
  static final _deviceInfoPlugin = DeviceInfoPlugin();

  static Future<String> getOperatingSystem() async =>
      switch (PlatformIndentify.deviceType) {
        DeviceType.isAndroid => 'Android',
        DeviceType.isIOS => 'iOS',
        DeviceType.isWeb => 'Web browser',
        DeviceType.isWindows => 'Windows',
        DeviceType.isMacOS => 'macOS',
        DeviceType.isLinux => 'Linux',
        DeviceType.isFuchsia => 'Fuchsia',
        DeviceType.isUnknown => notAvailable,
      };

  static Future<String> getScreenResolution() async {
    final size = PlatformDispatcher.instance.views.first.physicalSize;
    return '${size.width.round()} × ${size.height.round()}';
  }

  static Future<String> getDeviceInfo() async {
    if (PlatformIndentify.deviceType == DeviceType.isAndroid) {
      final info = await _deviceInfoPlugin.androidInfo;
      return '${info.manufacturer} ${info.model}';
    } else if (PlatformIndentify.deviceType == DeviceType.isIOS) {
      final info = await _deviceInfoPlugin.iosInfo;
      return '${info.name} (${info.model})';
    } else if (PlatformIndentify.deviceType == DeviceType.isWeb) {
      final info = await _deviceInfoPlugin.webBrowserInfo;
      return browserLabel(info.browserName);
    } else if (PlatformIndentify.deviceType == DeviceType.isWindows) {
      final info = await _deviceInfoPlugin.windowsInfo;
      return info.computerName;
    } else if (PlatformIndentify.deviceType == DeviceType.isMacOS) {
      final info = await _deviceInfoPlugin.macOsInfo;
      return '${info.computerName} (${info.modelName})';
    } else if (PlatformIndentify.deviceType == DeviceType.isLinux) {
      final info = await _deviceInfoPlugin.linuxInfo;
      return info.prettyName;
    } else {
      throw UnimplementedError();
    }
  }

  /// The operating system's version, such as "Android 15 (API 35)".
  static Future<String?> getDeviceVersion() async {
    if (PlatformIndentify.deviceType == DeviceType.isAndroid) {
      final info = await _deviceInfoPlugin.androidInfo;
      return 'Android ${info.version.release} (API ${info.version.sdkInt})';
    } else if (PlatformIndentify.deviceType == DeviceType.isIOS) {
      final info = await _deviceInfoPlugin.iosInfo;
      return '${info.systemName} ${info.systemVersion}';
    } else if (PlatformIndentify.deviceType == DeviceType.isWeb) {
      // The browser only says which platform it runs on, such as "Win32".
      final info = await _deviceInfoPlugin.webBrowserInfo;
      return info.platform;
    } else if (PlatformIndentify.deviceType == DeviceType.isWindows) {
      final info = await _deviceInfoPlugin.windowsInfo;
      return [
        info.productName,
        info.displayVersion,
        '(build ${info.buildNumber})',
      ].where((part) => part.isNotEmpty).join(' ');
    } else if (PlatformIndentify.deviceType == DeviceType.isMacOS) {
      final info = await _deviceInfoPlugin.macOsInfo;
      return 'macOS ${info.majorVersion}.${info.minorVersion}'
          '.${info.patchVersion}';
    } else if (PlatformIndentify.deviceType == DeviceType.isLinux) {
      final info = await _deviceInfoPlugin.linuxInfo;
      return info.version ?? info.prettyName;
    } else {
      throw UnimplementedError();
    }
  }

  static Future<Map<String, Object?>> getInfo() async {
    try {
      if (PlatformIndentify.deviceType == DeviceType.isAndroid) {
        return readAndroidInfo(await _deviceInfoPlugin.androidInfo);
      } else if (PlatformIndentify.deviceType == DeviceType.isIOS) {
        return readIosInfo(await _deviceInfoPlugin.iosInfo);
      } else if (PlatformIndentify.deviceType == DeviceType.isWeb) {
        return readWebInfo(await _deviceInfoPlugin.webBrowserInfo);
      } else if (PlatformIndentify.deviceType == DeviceType.isWindows) {
        return readWindowsInfo(await _deviceInfoPlugin.windowsInfo);
      } else if (PlatformIndentify.deviceType == DeviceType.isMacOS) {
        return readMacOsInfo(await _deviceInfoPlugin.macOsInfo);
      } else if (PlatformIndentify.deviceType == DeviceType.isLinux) {
        return readLinuxInfo(await _deviceInfoPlugin.linuxInfo);
      } else {
        throw UnimplementedError();
      }
    } on PlatformException {
      return {'Error': 'Could not read the device details.'};
    }
  }

  /// The browser's name as people know it, such as "Chrome".
  static String browserLabel(BrowserName name) => switch (name) {
    BrowserName.firefox => 'Firefox',
    BrowserName.samsungInternet => 'Samsung Internet',
    BrowserName.opera => 'Opera',
    BrowserName.msie => 'Internet Explorer',
    BrowserName.edge => 'Edge',
    BrowserName.chrome => 'Chrome',
    BrowserName.safari => 'Safari',
    BrowserName.unknown => 'Unknown browser',
  };

  @visibleForTesting
  static Map<String, Object?> readAndroidInfo(AndroidDeviceInfo info) => {
    'Brand': info.brand,
    'Manufacturer': info.manufacturer,
    'Model': info.model,
    'Device': info.device,
    'Physical device': info.isPhysicalDevice,
    'Android version': info.version.release,
    'API level': info.version.sdkInt,
    'Security patch': info.version.securityPatch,
    'Preview SDK': info.version.previewSdkInt,
    'Incremental build': info.version.incremental,
    'Release code name': info.version.codename,
    'Base OS': info.version.baseOS,
    'Board': info.board,
    'Bootloader': info.bootloader,
    'Display build': info.display,
    'Fingerprint': info.fingerprint,
    'Hardware': info.hardware,
    'Build host': info.host,
    'Build ID': info.id,
    'Product': info.product,
    'Supported 32-bit ABIs': info.supported32BitAbis,
    'Supported 64-bit ABIs': info.supported64BitAbis,
    'Supported ABIs': info.supportedAbis,
    'Build tags': info.tags,
    'Build type': info.type,
    'System features': info.systemFeatures,
  };

  @visibleForTesting
  static Map<String, Object?> readIosInfo(IosDeviceInfo info) => {
    'Name': info.name,
    'Model': info.model,
    'Localized model': info.localizedModel,
    'System': info.systemName,
    'System version': info.systemVersion,
    'Physical device': info.isPhysicalDevice,
    'Identifier for vendor': info.identifierForVendor,
    'Machine': info.utsname.machine,
    'Kernel': info.utsname.sysname,
    'Kernel release': info.utsname.release,
    'Kernel version': info.utsname.version,
    'Network name': info.utsname.nodename,
  };

  @visibleForTesting
  static Map<String, Object?> readWebInfo(WebBrowserInfo info) {
    final memory = info.deviceMemory;
    return {
      'Browser': browserLabel(info.browserName),
      'Platform': info.platform,
      'Language': info.language,
      // Browsers round this down and cap it, so it is a lower bound.
      'Device memory': memory == null
          ? null
          : 'At least ${formatGigabytes(memory)}',
      'Logical processors': info.hardwareConcurrency,
      'Max touch points': info.maxTouchPoints,
      'User agent': info.userAgent,
      'Vendor': info.vendor,
      'Vendor version': info.vendorSub,
      'Product': info.product,
      'Product build': info.productSub,
    };
  }

  @visibleForTesting
  static Map<String, Object?> readWindowsInfo(WindowsDeviceInfo info) => {
    'Computer name': info.computerName,
    'Logical processors': info.numberOfCores,
    'Memory': formatGigabytes(info.systemMemoryInMegabytes / 1024),
  };

  @visibleForTesting
  static Map<String, Object?> readMacOsInfo(MacOsDeviceInfo info) => {
    'Computer name': info.computerName,
    'Model': info.modelName,
    'Model ID': info.model,
    'Architecture': info.arch,
    'Active CPUs': info.activeCPUs,
    // Apple silicon Macs report 0.
    'CPU frequency': info.cpuFrequency > 0
        ? '${(info.cpuFrequency / 1e9).toStringAsFixed(2)} GHz'
        : null,
    'Memory': formatGigabytes(info.memorySize / (1024 * 1024 * 1024)),
    'Host name': info.hostName,
    'Kernel version': info.kernelVersion,
    'OS release': info.osRelease,
    'System GUID': info.systemGUID,
  };

  @visibleForTesting
  static Map<String, Object?> readLinuxInfo(LinuxDeviceInfo info) => {
    'Distribution': info.prettyName,
    'Name': info.name,
    'Version': info.version,
    'Version ID': info.versionId,
    'Version code name': info.versionCodename,
    'ID': info.id,
    'Based on': info.idLike,
    'Variant': info.variant,
    'Variant ID': info.variantId,
    'Build ID': info.buildId,
    'Machine ID': info.machineId,
  };
}

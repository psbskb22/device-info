import 'package:device_info/api/device_info_api.dart';
import 'package:device_info/api/network_info_api.dart';
import 'package:device_info/app/common/functions/info_format.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatInfoValue', () {
    test('shows missing and blank values as not available', () {
      expect(formatInfoValue(null), notAvailable);
      expect(formatInfoValue(''), notAvailable);
      expect(formatInfoValue('  '), notAvailable);
      expect(formatInfoValue(const <String>[]), notAvailable);
    });

    test('shows booleans as Yes and No', () {
      expect(formatInfoValue(true), 'Yes');
      expect(formatInfoValue(false), 'No');
    });

    test('shows enums by name, not as Type.value', () {
      expect(formatInfoValue(BrowserName.chrome), 'Chrome');
      expect(formatInfoValue(BrowserName.samsungInternet), 'Samsung Internet');
    });

    test('joins lists and leaves other values as they are', () {
      expect(formatInfoValue(['arm64-v8a', 'x86_64']), 'arm64-v8a, x86_64');
      expect(formatInfoValue(24), '24');
      expect(formatInfoValue('Pixel 9'), 'Pixel 9');
    });
  });

  test('formatGigabytes keeps one decimal only when needed', () {
    expect(formatGigabytes(32), '32 GB');
    expect(formatGigabytes(32768 / 1024), '32 GB');
    expect(formatGigabytes(7.5), '7.5 GB');
  });

  test('browserLabel gives the name people know', () {
    expect(DeviceInfoApi.browserLabel(BrowserName.chrome), 'Chrome');
    expect(DeviceInfoApi.browserLabel(BrowserName.msie), 'Internet Explorer');
  });

  test('readWebInfo labels the browser details', () {
    final info = DeviceInfoApi.readWebInfo(WebBrowserInfo.fromMap({
      'userAgent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
          'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 '
          'Safari/537.36',
      'platform': 'Win32',
      'deviceMemory': 8.0,
      'hardwareConcurrency': 24,
    }));
    expect(info['Browser'], 'Chrome');
    expect(info['Platform'], 'Win32');
    expect(info['Device memory'], 'At least 8 GB');
    expect(info['Logical processors'], 24);
    expect(info['Language'], isNull);
    expect(info.keys, everyElement(isNot(contains(':'))));
  });

  test('readMacOsInfo turns bytes and hertz into GB and GHz', () {
    final info = DeviceInfoApi.readMacOsInfo(MacOsDeviceInfo.fromMap({
      'computerName': 'Studio',
      'hostName': 'studio.local',
      'arch': 'arm64',
      'model': 'Mac14,13',
      'modelName': 'Mac Studio',
      'kernelVersion': 'Darwin 24',
      'osRelease': '24.0.0',
      'majorVersion': 15,
      'minorVersion': 0,
      'patchVersion': 0,
      'activeCPUs': 12,
      'memorySize': 32 * 1024 * 1024 * 1024,
      'cpuFrequency': 0,
      'systemGUID': null,
    }));
    expect(info['Memory'], '32 GB');
    // Apple silicon reports no frequency.
    expect(info['CPU frequency'], isNull);
  });

  test('NetworkInfoApi.unquote takes off the quotes Android adds', () {
    expect(NetworkInfoApi.unquote('"Home Wi-Fi"'), 'Home Wi-Fi');
    expect(NetworkInfoApi.unquote('Home Wi-Fi'), 'Home Wi-Fi');
    expect(NetworkInfoApi.unquote('"'), '"');
    expect(NetworkInfoApi.unquote(null), isNull);
  });
}

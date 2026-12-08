import 'package:device_info/api/device_info_api.dart';
import 'package:device_info/api/ip_info_api.dart';
import 'package:device_info/api/package_info_api.dart';
import 'package:device_info/api/platform_indentify.dart';
import 'package:device_info/app/common/widgets/app_widgets/info_widget.dart';
import 'package:material_ui/material_ui.dart';

/// The device tab: an overview of the device and this app, then everything
/// the platform says about the hardware.
class DeviceInfoPage extends StatefulWidget {
  const DeviceInfoPage({super.key});

  @override
  State<DeviceInfoPage> createState() => _DeviceInfoPageState();
}

class _DeviceInfoPageState extends State<DeviceInfoPage> {
  Map<String, Object?> overview = {};
  Map<String, Object?> deviceInfo = {};

  @override
  void initState() {
    super.initState();
    // Each card shows as soon as it has loaded; the overview waits for the
    // public IP address, which comes from the network.
    _loadOverview();
    _loadDeviceInfo();
  }

  Future<void> _loadOverview() async {
    final packageName = await PackageInfoApi.getPackageName();
    final appVersion = await PackageInfoApi.getAppVersion();
    final ipAddress = await IpInfoApi.getIPAddress();
    final device = await DeviceInfoApi.getDeviceInfo();
    final deviceVersion = await DeviceInfoApi.getDeviceVersion();
    final operatingSystem = await DeviceInfoApi.getOperatingSystem();
    final screenResolution = await DeviceInfoApi.getScreenResolution();

    if (!mounted) return;
    setState(
      () => overview = {
        'Device': device,
        'Operating system': operatingSystem,
        'OS version': deviceVersion,
        'Screen resolution': screenResolution,
        'Public IP address': ipAddress,
        'App version': appVersion,
        PlatformIndentify.deviceType == DeviceType.isAndroid
                ? 'Package name'
                : 'Bundle ID':
            packageName,
      },
    );
  }

  Future<void> _loadDeviceInfo() async {
    final deviceInfo = await DeviceInfoApi.getInfo();

    if (!mounted) return;
    setState(() => this.deviceInfo = deviceInfo);
  }

  @override
  Widget build(BuildContext context) {
    return InfoWidget(
      title: 'Overview',
      map: overview,
      sections: {'Hardware': deviceInfo},
    );
  }
}

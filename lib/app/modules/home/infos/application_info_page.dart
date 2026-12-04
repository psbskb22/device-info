import 'package:device_info/api/device_info_api.dart';
import 'package:device_info/api/ip_info_api.dart';
import 'package:device_info/api/package_info_api.dart';
import 'package:device_info/api/platform_indentify.dart';
import 'package:device_info/app/common/widgets/app_widgets/info_widget.dart';
import 'package:material_ui/material_ui.dart';

class ApplicationInfoPage extends StatefulWidget {
  const ApplicationInfoPage({super.key});

  @override
  State<ApplicationInfoPage> createState() => _ApplicationInfoPageState();
}

class _ApplicationInfoPageState extends State<ApplicationInfoPage> {
  Map<String, Object?> map = {};

  @override
  void initState() {
    super.initState();

    init();
  }

  Future<void> init() async {
    final packageName = await PackageInfoApi.getPackageName();
    final appVersion = await PackageInfoApi.getAppVersion();
    final ipAddress = await IpInfoApi.getIPAddress();
    final device = await DeviceInfoApi.getDeviceInfo();
    final deviceVersion = await DeviceInfoApi.getDeviceVersion();
    final operatingSystem = await DeviceInfoApi.getOperatingSystem();
    final screenResolution = await DeviceInfoApi.getScreenResolution();

    if (!mounted) return;

    setState(
      () => map = {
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

  @override
  Widget build(BuildContext context) {
    return InfoWidget(map: map);
  }
}

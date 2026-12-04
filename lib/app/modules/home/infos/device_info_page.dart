import 'package:device_info/api/device_info_api.dart';
import 'package:device_info/app/common/widgets/app_widgets/info_widget.dart';

import 'package:material_ui/material_ui.dart';

class DeviceInfoPage extends StatefulWidget {
  const DeviceInfoPage({super.key});

  @override
  State<DeviceInfoPage> createState() => _DeviceInfoPageState();
}

class _DeviceInfoPageState extends State<DeviceInfoPage> {
  Map<String, dynamic> deviceInfo = {};

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    final deviceInfo = await DeviceInfoApi.getInfo();

    if (!mounted) return;
    setState(() => this.deviceInfo = deviceInfo);
  }

  @override
  Widget build(BuildContext context) {
    return InfoWidget(map: deviceInfo);
  }
}

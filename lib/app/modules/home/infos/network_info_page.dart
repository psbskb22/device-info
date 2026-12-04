import 'package:device_info/api/network_info_api.dart';
import 'package:device_info/app/common/widgets/app_widgets/info_widget.dart';
import 'package:material_ui/material_ui.dart';

class NetworkInfoPage extends StatefulWidget {
  const NetworkInfoPage({super.key});

  @override
  State<NetworkInfoPage> createState() => _NetworkInfoPageState();
}

class _NetworkInfoPageState extends State<NetworkInfoPage> {
  Map<String, dynamic> networkInfo = {};

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    final networkInfo = await NetworkInfoApi.getNetworkInfo();

    if (!mounted) return;

    setState(() => this.networkInfo = networkInfo);
  }

  @override
  Widget build(BuildContext context) {
    return InfoWidget(map: networkInfo);
  }
}

import 'package:device_info/api/network_info_api.dart';
import 'package:device_info/api/wifi_access.dart';
import 'package:device_info/app/common/widgets/app_widgets/info_widget.dart';
import 'package:device_info/app/modules/home/infos/wifi_access_card.dart';
import 'package:material_ui/material_ui.dart';

class NetworkInfoPage extends StatefulWidget {
  const NetworkInfoPage({super.key});

  @override
  State<NetworkInfoPage> createState() => _NetworkInfoPageState();
}

class _NetworkInfoPageState extends State<NetworkInfoPage> {
  Map<String, Object?> networkInfo = {};
  WifiAccess access = WifiAccess.notNeeded;
  bool asking = false;

  /// Reads again when the person comes back, from the app or location
  /// settings, or from the permission dialog.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: init);
    init();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> init() async {
    final status = await WifiAccessApi.status();
    final networkInfo = await NetworkInfoApi.getNetworkInfo();

    if (!mounted) return;

    setState(() {
      this.networkInfo = networkInfo;
      // Android only says "for good" straight after a request; keep it until
      // something changes in the settings.
      final stillBlocked = access == WifiAccess.permanentlyDenied &&
          status == WifiAccess.denied;
      if (!stillBlocked) access = status;
    });
  }

  Future<void> _onAction() async {
    switch (access) {
      case WifiAccess.denied || WifiAccess.approximate:
        final before = access;
        setState(() => asking = true);
        var result = await WifiAccessApi.request();
        // Turning down precise location twice stops Android asking.
        if (before == WifiAccess.approximate &&
            result == WifiAccess.approximate) {
          result = WifiAccess.permanentlyDenied;
        }
        if (!mounted) return;
        setState(() {
          asking = false;
          access = result;
        });
        if (result.canReadWifi) await init();
      case WifiAccess.permanentlyDenied:
        await WifiAccessApi.openAppSettings();
      case WifiAccess.locationOff:
        await WifiAccessApi.openLocationSettings();
      case WifiAccess.granted || WifiAccess.notNeeded:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return InfoWidget(
      map: networkInfo,
      header: WifiAccessCard(
        access: access,
        busy: asking,
        onAction: _onAction,
      ),
    );
  }
}

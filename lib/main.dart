import 'package:device_info/api/network_info_api.dart';
import 'package:device_info/api/platform_indentify.dart';
import 'package:device_info/app/modules/home/bindings/home_binding.dart';
import 'package:device_info/app/routes/app_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

final PlatformIndentify platformIndentify = PlatformIndentify();
final NetworkInfoApi networkInfoApi = NetworkInfoApi();

Future main() async {
  WidgetsFlutterBinding.ensureInitialized();
  networkInfoApi.enablePlatformOverrideForDesktop();
  platformIndentify.getPlatformInit();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Device Infos',
      theme: ThemeData(primarySwatch: Colors.blue),
      initialBinding: HomeBinding(),
      initialRoute: AppPages.INITIAL,
      getPages: AppPages.routes,
    );
  }
}

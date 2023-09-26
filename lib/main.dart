import 'package:device_info/api/network_info_api.dart';
import 'package:device_info/api/platform_indentify.dart';
import 'package:device_info/app/modules/home/bindings/home_binding.dart';
import 'package:device_info/app/routes/app_pages.dart';
import 'package:device_info/resources/app_colors.dart';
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
      title: 'Device Info',
      theme: ThemeData(
          primaryColor: AppColors.primary,
          colorScheme: ColorScheme(
              brightness: Brightness.light,
              primary: AppColors.primary,
              onPrimary: AppColors.primary,
              secondary: AppColors.secondary,
              onSecondary: AppColors.secondary,
              tertiary: AppColors.tertiary,
              onTertiary: AppColors.tertiary,
              error: Colors.redAccent,
              onError: Colors.red,
              background: Colors.white,
              onBackground: Colors.black,
              surface: Colors.black,
              onSurface: Colors.white)),
      initialBinding: HomeBinding(),
      initialRoute: AppPages.INITIAL,
      getPages: AppPages.routes,
    );
  }
}

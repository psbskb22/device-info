import 'package:device_info/api/platform_indentify.dart';
import 'package:device_info/app/di.dart';
import 'package:device_info/app/modules/home/views/home_view.dart';
import 'package:device_info/resources/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

final PlatformIndentify platformIndentify = PlatformIndentify();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  platformIndentify.getPlatformInit();
  registerDependencies();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Device Info',
      theme: ThemeData(
        primaryColor: AppColors.primary,
        colorScheme: ColorScheme.light(
          primary: AppColors.primary,
          onPrimary: Colors.black,
          secondary: AppColors.secondary,
          onSecondary: Colors.black,
          tertiary: AppColors.tertiary,
          onTertiary: Colors.black,
          error: Colors.redAccent,
          onError: Colors.white,
          surface: Colors.white,
          onSurface: Colors.black,
        ),
      ),
      home: const HomeView(),
    );
  }
}

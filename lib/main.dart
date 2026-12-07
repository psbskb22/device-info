import 'package:device_info/api/platform_indentify.dart';
import 'package:device_info/app/di.dart';
import 'package:device_info/app/modules/home/views/home_view.dart';
import 'package:device_info/app/theme.dart';
import 'package:device_info/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

final PlatformIndentify platformIndentify = PlatformIndentify();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  platformIndentify.getPlatformInit();
  registerDependencies();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Device Info',
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: const HomeView(),
    );
  }
}

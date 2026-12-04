import 'package:just_di/just_di.dart';

import 'modules/home/stores/battery_store.dart';

/// Registers the app's services with just_di. Call once, before `runApp`.
void registerDependencies() {
  JustDi.registerLazySingleton<BatteryStore>(
    () => BatteryStore()..start(),
    dispose: (store) => store.dispose(),
  );
}

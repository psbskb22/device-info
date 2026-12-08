import 'package:just_di/just_di.dart';

import 'modules/home/stores/battery_store.dart';
import 'modules/home/stores/connection_store.dart';
import 'modules/home/stores/performance_focus.dart';
import 'modules/home/stores/usage_store.dart';

/// Registers the app's services with just_di. Call once, before `runApp`.
void registerDependencies() {
  JustDi.registerLazySingleton<BatteryStore>(
    () => BatteryStore()..start(),
    dispose: (store) => store.dispose(),
  );
  JustDi.registerLazySingleton<ConnectionStore>(
    () => ConnectionStore()..start(),
    dispose: (store) => store.dispose(),
  );
  JustDi.registerLazySingleton<PerformanceFocus>(
    PerformanceFocus.new,
    dispose: (focus) => focus.dispose(),
  );
  // The usage tab starts and stops this one, so it only polls while shown.
  JustDi.registerLazySingleton<UsageStore>(
    UsageStore.new,
    dispose: (store) => store.dispose(),
  );
}

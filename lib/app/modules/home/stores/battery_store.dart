import 'package:just_signals/just_signals.dart';

import 'battery_reader.dart';
import 'battery_reading.dart';
import 'polling_store.dart';

export 'battery_reading.dart';

/// Reads the battery once; `null` where the device has no battery data.
typedef BatteryReader = Future<BatteryReading?> Function();

/// Polls the battery and publishes each reading on [reading].
///
/// `null` means "no reading yet" or "not available on this device".
/// Because [BatteryReading] has value equality, an unchanged reading does not
/// rebuild anything.
class BatteryStore extends PollingStore<BatteryReading> {
  BatteryStore({
    BatteryReader? read,
    super.interval = const Duration(seconds: 5),
  }) : super(read: read ?? readDeviceBattery, name: 'battery');

  Signal<BatteryReading?> get reading => value;
}

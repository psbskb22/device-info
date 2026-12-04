import 'package:flutter/foundation.dart' show immutable;

/// One reading of the battery, as the home screen shows it.
///
/// Every platform reports [level]; the others are `null` where the platform
/// does not report them.
@immutable
class BatteryReading {
  const BatteryReading({
    required this.level,
    this.health,
    this.voltageMv,
    this.isCharging,
    this.chargeMah,
  });

  /// Reads the map the native side sends for `getBatteryInfo` on the battery
  /// channel. `null` when it carries no level.
  ///
  /// Keys: `level` (0–100), `health` (an id such as `good`), `voltageMv`,
  /// `isCharging` and `chargeCounterUah` (charge left, in µAh).
  static BatteryReading? fromChannel(Map<String, Object?> info) {
    final level = info['level'] as int?;
    if (level == null) return null;
    final chargeCounterUah = info['chargeCounterUah'] as int?;
    return BatteryReading(
      level: level,
      health: info['health'] as String?,
      voltageMv: info['voltageMv'] as int?,
      isCharging: info['isCharging'] as bool?,
      chargeMah: chargeCounterUah == null ? null : chargeCounterUah ~/ 1000,
    );
  }

  /// Charge level, 0–100.
  final int level;

  /// Battery health as an id such as `good` or `over_voltage`.
  final String? health;
  final int? voltageMv;

  /// `true` while charging, `false` while running on the battery, and `null`
  /// when plugged in but not charging (full, for example) or unknown.
  final bool? isCharging;

  /// Charge left in the battery, in mAh.
  final int? chargeMah;

  @override
  bool operator ==(Object other) =>
      other is BatteryReading &&
      other.level == level &&
      other.health == health &&
      other.voltageMv == voltageMv &&
      other.isCharging == isCharging &&
      other.chargeMah == chargeMah;

  @override
  int get hashCode =>
      Object.hash(level, health, voltageMv, isCharging, chargeMah);
}

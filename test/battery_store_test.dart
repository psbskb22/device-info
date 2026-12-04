import 'package:device_info/app/modules/home/stores/battery_store.dart';
import 'package:flutter_test/flutter_test.dart';

const _full = BatteryReading(
  level: 100,
  health: 'good',
  voltageMv: 4300,
  isCharging: false,
  chargeMah: 5000,
);

void main() {
  test('fromChannel reads the map MainActivity sends', () {
    final reading = BatteryReading.fromChannel({
      'level': 76,
      'health': 'good',
      'voltageMv': 4120,
      'isCharging': true,
      'chargeCounterUah': 3456789,
    });
    expect(
      reading,
      const BatteryReading(
        level: 76,
        health: 'good',
        voltageMv: 4120,
        isCharging: true,
        chargeMah: 3456,
      ),
    );
  });

  test('fromChannel keeps values the device does not report as null', () {
    final reading = BatteryReading.fromChannel({
      'level': 12,
      'health': 'unknown',
      'voltageMv': null,
      'isCharging': false,
      'chargeCounterUah': null,
    });
    expect(reading.voltageMv, isNull);
    expect(reading.chargeMah, isNull);
    expect(reading.level, 12);
  });

  test('refresh publishes what the reader returns', () async {
    final store = BatteryStore(read: () async => _full);
    addTearDown(store.dispose);

    expect(store.reading.value, isNull);
    await store.refresh();
    expect(store.reading.value, _full);
  });

  test('an equal reading does not notify listeners', () async {
    var level = 50;
    final store = BatteryStore(read: () async => BatteryReading(level: level));
    addTearDown(store.dispose);

    var notifications = 0;
    await store.refresh();
    store.reading.addListener(() => notifications++);

    await store.refresh(); // same level
    expect(notifications, 0);

    level = 51;
    await store.refresh();
    expect(notifications, 1);
    expect(store.reading.value?.level, 51);
  });

  test('a failing read keeps the last reading', () async {
    var fail = false;
    final store = BatteryStore(
      read: () async => fail ? throw StateError('no battery') : _full,
    );
    addTearDown(store.dispose);

    await store.refresh();
    fail = true;
    await store.refresh();
    expect(store.reading.value, _full);
  });

  test('start reads once immediately and only starts one timer', () async {
    var reads = 0;
    final store = BatteryStore(
      read: () async {
        reads++;
        return _full;
      },
      interval: const Duration(hours: 1),
    );
    addTearDown(store.dispose);

    store.start();
    store.start();
    await Future<void>.delayed(Duration.zero);
    expect(reads, 1);
  });

  test('a reading that arrives after dispose is dropped', () async {
    final store = BatteryStore(read: () async => _full);
    final pending = store.refresh();
    store.dispose();
    await pending; // must not throw on the disposed signal
  });
}

import 'package:device_info/app/modules/home/stores/battery_reader_native.dart';
import 'package:device_info/app/modules/home/stores/battery_store.dart';
import 'package:flutter/services.dart';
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
    // iOS and Windows send only these two keys.
    final reading = BatteryReading.fromChannel({
      'level': 12,
      'isCharging': false,
    });
    expect(reading, const BatteryReading(level: 12, isCharging: false));
  });

  test('fromChannel gives no reading without a level', () {
    expect(BatteryReading.fromChannel({'isCharging': true}), isNull);
  });

  group('readDeviceBattery (native)', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(batteryChannel, null));

    test('asks the battery channel for getBatteryInfo', () async {
      MethodCall? asked;
      messenger.setMockMethodCallHandler(batteryChannel, (call) async {
        asked = call;
        return {'level': 64, 'isCharging': true, 'voltageMv': 4010};
      });
      final reading = await readDeviceBattery();
      expect(asked?.method, 'getBatteryInfo');
      expect(
        reading,
        const BatteryReading(level: 64, isCharging: true, voltageMv: 4010),
      );
    });

    test('a device without a battery answers null', () async {
      messenger.setMockMethodCallHandler(batteryChannel, (_) async => null);
      expect(await readDeviceBattery(), isNull);
    });

    test('a platform without a handler gives null', () async {
      expect(await readDeviceBattery(), isNull);
    });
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

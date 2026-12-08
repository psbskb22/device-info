import 'package:device_info/app/common/functions/info_format.dart';
import 'package:device_info/app/modules/home/stores/usage_reader_native.dart';
import 'package:device_info/app/modules/home/stores/usage_store.dart';
import 'package:flutter_test/flutter_test.dart';

const _gb = 1024 * 1024 * 1024;

void main() {
  group('UsageSample.fromChannel', () {
    test('reads the map the native side sends', () {
      final sample = UsageSample.fromChannel({
        'cpuBusy': 400,
        'cpuTotal': 1000,
        'cpuFrequencyMhz': 1800,
        'gpuPercent': 12.5,
        'memoryTotalBytes': 16 * _gb,
        'memoryAvailableBytes': 6 * _gb,
        'volumes': [
          {'name': 'C:', 'totalBytes': 500 * _gb, 'freeBytes': 100 * _gb},
        ],
        'processes': [
          {'pid': 4, 'name': 'System', 'cpuMs': 9000, 'memoryBytes': 1024},
        ],
        'allProcesses': true,
      });
      expect(sample.cpuBusy, 400);
      expect(sample.cpuTotal, 1000);
      expect(sample.cpuFrequencyMhz, 1800);
      expect(sample.gpuPercent, 12.5);
      expect(sample.memoryTotalBytes, 16 * _gb);
      expect(sample.memoryAvailableBytes, 6 * _gb);
      expect(sample.volumes.single.name, 'C:');
      expect(sample.volumes.single.usedBytes, 400 * _gb);
      expect(sample.volumes.single.percent, 80);
      expect(sample.processes.single.name, 'System');
      expect(sample.processes.single.cpuMs, 9000);
      expect(sample.allProcesses, isTrue);
    });

    test('takes a whole-number GPU load, and keeps it within 0–100', () {
      expect(UsageSample.fromChannel({'gpuPercent': 7}).gpuPercent, 7.0);
      expect(UsageSample.fromChannel({'gpuPercent': 140.0}).gpuPercent, 100.0);
    });

    test('leaves out what the platform does not send', () {
      final sample = UsageSample.fromChannel({});
      expect(sample.cpuBusy, isNull);
      expect(sample.gpuPercent, isNull);
      expect(sample.volumes, isEmpty);
      expect(sample.processes, isEmpty);
      expect(sample.allProcesses, isFalse);
    });

    test('drops volumes and processes it cannot use', () {
      final sample = UsageSample.fromChannel({
        'volumes': [
          {'totalBytes': 0, 'freeBytes': 0},
          {'totalBytes': 100},
          {'totalBytes': 100, 'freeBytes': 250},
        ],
        'processes': [
          {'pid': 1, 'name': ''},
          {'name': 'orphan'},
          {'pid': 2, 'name': 'ok'},
        ],
      });
      expect(sample.volumes.single.freeBytes, 100); // not more than the total
      expect(sample.processes.single.name, 'ok');
    });
  });

  group('UsageReading.from', () {
    test('has no CPU load from the first sample', () {
      final reading = UsageReading.from(
        const UsageSample(cpuBusy: 400, cpuTotal: 1000),
        cores: 8,
      );
      expect(reading.cpuReported, isTrue);
      expect(reading.cpuPercent, isNull);
      expect(reading.cores, 8);
    });

    test('works the CPU load out from two samples', () {
      final reading = UsageReading.from(
        const UsageSample(cpuBusy: 450, cpuTotal: 1200),
        previous: const UsageSample(cpuBusy: 400, cpuTotal: 1000),
        elapsed: const Duration(seconds: 2),
      );
      expect(reading.cpuPercent, 25);
    });

    test('gives no CPU load when a counter starts over', () {
      final reading = UsageReading.from(
        const UsageSample(cpuBusy: 5, cpuTotal: 10),
        previous: const UsageSample(cpuBusy: 400, cpuTotal: 1000),
        elapsed: const Duration(seconds: 2),
      );
      expect(reading.cpuPercent, isNull);
    });

    test('says when the system does not share its CPU load', () {
      final reading = UsageReading.from(
        const UsageSample(cpuFrequencyMhz: 1800),
        previous: const UsageSample(cpuFrequencyMhz: 1500),
        elapsed: const Duration(seconds: 2),
      );
      expect(reading.cpuReported, isFalse);
      expect(reading.cpuPercent, isNull);
      expect(reading.cpuFrequencyMhz, 1800);
      expect(reading.isEmpty, isFalse);
    });

    test('reports memory in use', () {
      final reading = UsageReading.from(
        const UsageSample(
          memoryTotalBytes: 16 * _gb,
          memoryAvailableBytes: 4 * _gb,
        ),
      );
      expect(reading.memory?.usedBytes, 12 * _gb);
      expect(reading.memory?.percent, 75);
    });

    test('adds up the processes of one app, busiest first', () {
      const before = UsageSample(
        allProcesses: true,
        processes: [
          ProcessSample(pid: 1, name: 'idle', cpuMs: 100, memoryBytes: 900),
          ProcessSample(pid: 2, name: 'chrome', cpuMs: 1000, memoryBytes: 100),
          ProcessSample(pid: 3, name: 'chrome', cpuMs: 2000, memoryBytes: 200),
        ],
      );
      const now = UsageSample(
        allProcesses: true,
        processes: [
          ProcessSample(pid: 1, name: 'idle', cpuMs: 100, memoryBytes: 900),
          ProcessSample(pid: 2, name: 'chrome', cpuMs: 1400, memoryBytes: 150),
          ProcessSample(pid: 3, name: 'chrome', cpuMs: 2400, memoryBytes: 250),
        ],
      );
      // 800 ms of CPU over 2 s on 4 cores is 10%.
      final reading = UsageReading.from(
        now,
        previous: before,
        elapsed: const Duration(seconds: 2),
        cores: 4,
      );
      expect(reading.allApps, isTrue);
      expect(reading.apps.map((app) => app.name), ['chrome', 'idle']);
      expect(reading.apps.first.cpuPercent, 10);
      expect(reading.apps.first.memoryBytes, 400);
      expect(reading.apps.first.processCount, 2);
      expect(reading.apps.last.cpuPercent, 0);
    });

    test('counts a new process, or a reused id, from zero', () {
      const before = UsageSample(
        processes: [
          ProcessSample(pid: 7, name: 'old', cpuMs: 5000, memoryBytes: 1),
        ],
      );
      const now = UsageSample(
        processes: [
          ProcessSample(pid: 7, name: 'new', cpuMs: 9000, memoryBytes: 1),
          ProcessSample(pid: 8, name: 'fresh', cpuMs: 4000, memoryBytes: 1),
        ],
      );
      final reading = UsageReading.from(
        now,
        previous: before,
        elapsed: const Duration(seconds: 2),
        cores: 4,
      );
      expect(reading.apps.map((app) => app.cpuPercent), [0, 0]);
    });

    test('orders apps by memory until there are loads', () {
      final reading = UsageReading.from(
        const UsageSample(
          processes: [
            ProcessSample(pid: 1, name: 'small', cpuMs: 9, memoryBytes: 10),
            ProcessSample(pid: 2, name: 'large', cpuMs: 1, memoryBytes: 90),
          ],
        ),
      );
      expect(reading.apps.map((app) => app.name), ['large', 'small']);
      expect(reading.apps.first.cpuPercent, isNull);
    });

    test('an empty sample gives an empty reading', () {
      expect(UsageReading.from(const UsageSample()).isEmpty, isTrue);
    });
  });

  group('readUsageSample (native)', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(usageChannel, null));

    test('asks the usage channel for getUsage', () async {
      String? asked;
      messenger.setMockMethodCallHandler(usageChannel, (call) async {
        asked = call.method;
        return {'memoryTotalBytes': 8 * _gb, 'memoryAvailableBytes': 2 * _gb};
      });
      final sample = await readUsageSample();
      expect(asked, 'getUsage');
      expect(sample?.memoryTotalBytes, 8 * _gb);
    });

    test('a platform without a handler gives an empty sample', () async {
      final sample = await readUsageSample();
      expect(UsageReading.from(sample!).isEmpty, isTrue);
    });
  });

  group('UsageStore', () {
    test('compares each sample with the one before', () async {
      var busy = 100;
      final store = UsageStore(
        sample: () async => UsageSample(cpuBusy: busy, cpuTotal: busy * 2),
        cores: 4,
      );
      addTearDown(store.dispose);

      await store.refresh();
      expect(store.reading.value?.cpuPercent, isNull);

      busy = 200;
      await store.refresh();
      expect(store.reading.value?.cpuPercent, 50);
      expect(store.reading.value?.cores, 4);
    });

    test(
      'start takes a second sample soon, and stop ends the polling',
      () async {
        var reads = 0;
        final store = UsageStore(
          sample: () async {
            reads++;
            return const UsageSample();
          },
          interval: const Duration(hours: 1),
          warmUp: const Duration(milliseconds: 20),
        );
        addTearDown(store.dispose);

        store.start();
        store.start();
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(reads, 2);
        expect(store.isRunning, isTrue);

        store.stop();
        expect(store.isRunning, isFalse);
        expect(store.reading.value, isNotNull); // keeps the last reading

        store.start();
        store.stop(); // cancels the warm-up read as well
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(reads, 3);
      },
    );
  });

  test(
    'UsageStore keeps the latest readings, and starts over after a stop',
    () async {
      var busy = 0;
      final store = UsageStore(
        sample: () async =>
            UsageSample(cpuBusy: busy += 10, cpuTotal: busy * 2),
        interval: const Duration(seconds: 2),
        historyLength: 3,
      );
      addTearDown(store.dispose);
      expect(store.history, isEmpty);
      expect(store.historySpan, const Duration(seconds: 6));

      for (var i = 0; i < 5; i++) {
        await store.refresh();
      }
      expect(store.history, hasLength(3));
      expect(store.history.last, same(store.reading.value));
      expect(store.history.first.cpuPercent, 50);

      store.stop();
      expect(store.history, isEmpty);
    },
  );

  test('UsageSample.fromChannel keeps the extra figures it knows', () {
    final sample = UsageSample.fromChannel({
      'cpuName': 'Example CPU 9000',
      'processCount': 312,
      'uptimeSeconds': 27832,
      'memoryCachedBytes': 3 * _gb,
      'handleCount': 'many',
      'somethingElse': 1,
    });
    expect(sample.cpuName, 'Example CPU 9000');
    expect(sample.stats, {
      UsageStat.processCount: 312,
      UsageStat.uptimeSeconds: 27832,
      UsageStat.memoryCachedBytes: 3 * _gb,
    });
    final reading = UsageReading.from(sample);
    expect(reading.cpuName, 'Example CPU 9000');
    expect(reading.stats[UsageStat.processCount], 312);
  });

  test('formatUptime counts days, hours, minutes and seconds', () {
    expect(formatUptime(0), '0:00:00:00');
    expect(formatUptime(27832), '0:07:43:52');
    expect(formatUptime(3 * 86400 + 61), '3:00:01:01');
  });

  test('UsageStore polls while anything is watching', () {
    final store = UsageStore(
      sample: () async => const UsageSample(),
      interval: const Duration(hours: 1),
    );
    addTearDown(store.dispose);

    store.watch();
    expect(store.isRunning, isTrue);
    // A second widget arrives before the first leaves.
    store.watch();
    store.unwatch();
    expect(store.isRunning, isTrue);
    store.unwatch();
    expect(store.isRunning, isFalse);
    store.unwatch(); // one too many changes nothing
    store.watch();
    expect(store.isRunning, isTrue);
  });

  group('formatBytes', () {
    test('uses the largest unit that fits', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(900), '900 B');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(150 << 20), '150 MB');
      expect(formatBytes(16 * _gb), '16 GB');
      expect(formatBytes(7 * _gb + _gb ~/ 2), '7.5 GB');
      expect(formatBytes(2048 * _gb), '2 TB');
    });
  });

  group('formatPercent', () {
    test('keeps a decimal only for small loads', () {
      expect(formatPercent(0), '0%');
      expect(formatPercent(4.25), '4.3%');
      expect(formatPercent(37.4), '37%');
      expect(formatPercent(100), '100%');
    });
  });
}

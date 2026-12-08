import 'package:device_info/app/common/widgets/app_widgets/info_widget.dart';
import 'package:device_info/app/modules/home/infos/usage_info_page.dart';
import 'package:device_info/app/modules/home/stores/battery_store.dart';
import 'package:device_info/app/modules/home/stores/usage_store.dart';
import 'package:device_info/app/modules/home/views/home_view.dart';
import 'package:device_info/app/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(
  Widget child, {
  Size size = const Size(400, 400),
  Brightness brightness = Brightness.light,
}) => MaterialApp(
  theme: buildTheme(brightness),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(size: size, child: child),
    ),
  ),
);

void main() {
  group('InfoWidget', () {
    testWidgets('shows a spinner until there is data', (tester) async {
      await tester.pumpWidget(_host(const InfoWidget(map: {})));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows each label with its formatted value', (tester) async {
      await tester.pumpWidget(
        _host(
          const InfoWidget(
            map: {
              'Model': 'Pixel 9',
              'Physical device': true,
              'Wi-Fi name': null,
              'Build tags': '',
            },
          ),
        ),
      );
      expect(find.text('Model'), findsOneWidget);
      expect(find.text('Pixel 9'), findsOneWidget);
      expect(find.text('Physical device'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);
      expect(find.text('Wi-Fi name'), findsOneWidget);
      expect(find.text('Build tags'), findsOneWidget);
      expect(find.text('Not available'), findsNWidgets(2));
      // One divider between each pair of rows.
      expect(find.byType(Divider), findsNWidgets(3));
    });

    testWidgets('puts the header above the card', (tester) async {
      await tester.pumpWidget(
        _host(const InfoWidget(map: {'Model': 'Pixel 9'}, header: Text('Hi'))),
      );
      expect(
        tester.getTopLeft(find.text('Hi')).dy,
        lessThan(tester.getTopLeft(find.text('Model')).dy),
      );
    });

    testWidgets('stacks label and value when narrow, sides them when wide', (
      tester,
    ) async {
      const map = {'Model': 'Pixel 9'};
      double offset() =>
          tester.getTopLeft(find.text('Pixel 9')).dy -
          tester.getTopLeft(find.text('Model')).dy;

      await tester.pumpWidget(_host(const InfoWidget(map: map)));
      expect(offset(), greaterThan(0));
      // Short rows start at the card's left edge, not centred in it.
      final cardLeft = tester.getTopLeft(find.byType(Card)).dx;
      expect(tester.getTopLeft(find.text('Model')).dx, cardLeft + 20);
      expect(tester.getTopLeft(find.text('Pixel 9')).dx, cardLeft + 20);

      await tester.pumpWidget(
        _host(const InfoWidget(map: map), size: const Size(800, 400)),
      );
      expect(offset(), 0);
    });
  });

  group('InfoTabBar', () {
    testWidgets('lays out its four labelled tabs without errors', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          InfoTabBar(
            pages: [
              for (final name in ['app', 'device', 'network', 'usage'])
                Text(name),
            ],
          ),
          size: const Size(320, 500),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(Tab), findsNWidgets(4));
      for (final label in ['App', 'Device', 'Network', 'Usage']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('device'), findsOneWidget); // opens on the device tab

      await tester.tap(find.text('Network'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('network'), findsOneWidget);
    });
  });

  group('UsageView', () {
    const reading = UsageReading(
      cpuPercent: 37.4,
      cpuReported: true,
      cores: 8,
      gpuPercent: 4.2,
      memory: MemoryUsage(
        totalBytes: 16 * 1024 * 1024 * 1024,
        availableBytes: 4 * 1024 * 1024 * 1024,
      ),
      volumes: [
        VolumeUsage(
          name: 'C:',
          totalBytes: 500 * 1024 * 1024 * 1024,
          freeBytes: 25 * 1024 * 1024 * 1024,
        ),
      ],
      apps: [
        AppUsage(
          name: 'chrome',
          cpuPercent: 12.5,
          memoryBytes: 2 * 1024 * 1024 * 1024,
          processCount: 14,
        ),
        AppUsage(name: 'explorer', cpuPercent: 0, memoryBytes: 150 << 20),
      ],
      allApps: true,
    );

    // Tall enough that the list builds every card.
    void useTallView(WidgetTester tester) {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('shows a spinner until there is a reading', (tester) async {
      await tester.pumpWidget(_host(const UsageView(reading: null)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('says so where nothing can be read', (tester) async {
      await tester.pumpWidget(_host(const UsageView(reading: UsageReading())));
      expect(find.text('Usage figures are not available here'), findsOneWidget);
      expect(find.byType(UsageMeter), findsNothing);
    });

    testWidgets('shows each meter and the busiest apps', (tester) async {
      useTallView(tester);
      await tester.pumpWidget(
        _host(const UsageView(reading: reading), size: const Size(400, 1400)),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(UsageMeter), findsNWidgets(4));
      expect(find.text('37%'), findsOneWidget);
      expect(find.text('8 cores'), findsOneWidget);
      expect(find.text('4.2%'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('12 GB of 16 GB used'), findsOneWidget);
      expect(find.text('Storage (C:)'), findsOneWidget);
      expect(find.text('95%'), findsOneWidget);
      expect(find.text('475 GB of 500 GB used · 25 GB free'), findsOneWidget);

      expect(find.text('Running apps'), findsOneWidget);
      expect(find.text('chrome (14)'), findsOneWidget);
      expect(find.text('13%'), findsOneWidget);
      expect(find.text('2 GB'), findsOneWidget);
      expect(find.text('explorer'), findsOneWidget);
      expect(find.text('150 MB'), findsOneWidget);
    });

    testWidgets('puts the meters two to a row when wide', (tester) async {
      useTallView(tester);
      await tester.pumpWidget(
        _host(const UsageView(reading: reading), size: const Size(800, 1400)),
      );
      expect(tester.takeException(), isNull);
      final cpu = tester.getRect(find.widgetWithText(UsageMeter, 'CPU'));
      final gpu = tester.getRect(find.widgetWithText(UsageMeter, 'GPU'));
      expect(cpu.top, gpu.top);
      expect(cpu.right, lessThan(gpu.left));
      expect(cpu.height, gpu.height);
    });

    testWidgets('explains the gaps on a phone', (tester) async {
      useTallView(tester);
      await tester.pumpWidget(
        _host(
          const UsageView(
            reading: UsageReading(
              cores: 8,
              cpuFrequencyMhz: 1804,
              memory: MemoryUsage(totalBytes: 8 << 30, availableBytes: 2 << 30),
              volumes: [
                VolumeUsage(totalBytes: 128 << 30, freeBytes: 64 << 30),
              ],
              apps: [
                AppUsage(
                  name: 'Device Info',
                  cpuPercent: null,
                  memoryBytes: 90 << 20,
                ),
              ],
            ),
          ),
          size: const Size(360, 1400),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('8 cores · 1.80 GHz · load is not shared with apps here'),
        findsOneWidget,
      );
      expect(find.text('Not reported by this device'), findsOneWidget);
      expect(find.text('Storage'), findsOneWidget);
      expect(find.text('This app'), findsOneWidget);
      expect(find.text('Device Info'), findsOneWidget);
      // CPU, GPU and the app's CPU have no figure yet.
      expect(find.text('--'), findsNWidgets(3));
    });
  });

  group('BatteryCard', () {
    // The liquid wave animates forever, so pump a fixed time instead of
    // pumpAndSettle.
    Future<void> pumpCard(
      WidgetTester tester,
      BatteryReading? reading, {
      bool vertical = false,
    }) async {
      await tester.pumpWidget(
        _host(
          BatteryCard(reading: reading, vertical: vertical),
          size: Size(vertical ? 320 : 400, 400),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }

    testWidgets('says when there is no reading', (tester) async {
      await pumpCard(tester, null);
      expect(find.text('--'), findsOneWidget);
      expect(find.text('Battery info not available'), findsOneWidget);
    });

    testWidgets('shows level, state, health, voltage and charge', (
      tester,
    ) async {
      await pumpCard(
        tester,
        const BatteryReading(
          level: 80,
          health: 'good',
          voltageMv: 4200,
          isCharging: true,
          chargeMah: 5000,
        ),
      );
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('Charging'), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
      expect(find.text('4200 mV'), findsOneWidget);
      expect(find.text('5000 mAh'), findsOneWidget);
    });

    testWidgets('leaves out details the platform does not give', (
      tester,
    ) async {
      await pumpCard(
        tester,
        const BatteryReading(level: 42, isCharging: false),
      );
      expect(find.text('42%'), findsOneWidget);
      expect(find.text('Discharging'), findsOneWidget);
      expect(find.textContaining('mV'), findsNothing);
      expect(find.textContaining('mAh'), findsNothing);
    });

    testWidgets('says "Plugged in" when full and not charging', (tester) async {
      await pumpCard(tester, const BatteryReading(level: 100));
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Plugged in'), findsOneWidget);
      expect(find.text('Charging'), findsNothing);
      expect(find.text('Discharging'), findsNothing);
    });

    testWidgets('puts the gauge above the details when vertical', (
      tester,
    ) async {
      await pumpCard(tester, const BatteryReading(level: 60), vertical: true);
      expect(
        tester.getBottomLeft(find.byType(BatteryGauge)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(BatteryDetails)).dy),
      );
    });
  });

  group('HomeLayout', () {
    Future<void> pumpLayout(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Scaffold(
            body: HomeLayout(
              battery: (vertical) => BatteryCard(
                reading: const BatteryReading(level: 100),
                vertical: vertical,
              ),
              info: const SizedBox.expand(key: Key('info')),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }

    testWidgets('puts the battery above the info on a phone', (tester) async {
      await pumpLayout(tester, const Size(390, 844));
      final battery = tester.getRect(find.byType(BatteryCard));
      final info = tester.getRect(find.byKey(const Key('info')));
      expect(battery.bottom, lessThanOrEqualTo(info.top));
      expect(info.height, greaterThan(500));
    });

    testWidgets('puts the battery beside the info in a wide window', (
      tester,
    ) async {
      await pumpLayout(tester, const Size(1280, 720));
      final battery = tester.getRect(find.byType(BatteryCard));
      final info = tester.getRect(find.byKey(const Key('info')));
      expect(battery.right, lessThanOrEqualTo(info.left));
      expect(battery.bottom, lessThanOrEqualTo(720));
      expect(info.height, greaterThan(650));
    });

    testWidgets('fits a phone held sideways', (tester) async {
      await pumpLayout(tester, const Size(844, 390));
      expect(find.byType(BatteryCard), findsOneWidget);
    });
  });

  group('theme', () {
    for (final brightness in Brightness.values) {
      testWidgets('builds the home widgets in ${brightness.name} mode', (
        tester,
      ) async {
        final theme = buildTheme(brightness);
        expect(theme.colorScheme.brightness, brightness);
        expect(theme.useMaterial3, isTrue);

        await tester.pumpWidget(
          _host(
            Column(
              children: [
                const BatteryCard(
                  reading: BatteryReading(level: 50, isCharging: true),
                ),
                const Expanded(child: InfoWidget(map: {'Model': 'Pixel 9'})),
              ],
            ),
            brightness: brightness,
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(
          Theme.of(tester.element(find.text('Model'))).brightness,
          brightness,
        );
      });
    }
  });
}

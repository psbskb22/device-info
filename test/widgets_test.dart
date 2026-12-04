import 'package:device_info/app/common/widgets/app_widgets/info_widget.dart';
import 'package:device_info/app/modules/home/stores/battery_store.dart';
import 'package:device_info/app/modules/home/views/home_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(body: SizedBox(width: 400, height: 400, child: child)),
    );

void main() {
  // Keep google_fonts off the network in tests; text falls back to the
  // default font.
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('InfoWidget', () {
    testWidgets('shows a spinner until there is data', (tester) async {
      await tester.pumpWidget(_host(const InfoWidget(map: {})));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows each entry and skips blank spacers', (tester) async {
      await tester.pumpWidget(_host(const InfoWidget(
        map: {'model': 'Pixel 9', '': '', 'brand': 'google', 'empty': ''},
      )));
      expect(find.text('model:'), findsOneWidget);
      expect(find.text('Pixel 9'), findsOneWidget);
      expect(find.text('brand:'), findsOneWidget);
      expect(find.text('empty:'), findsNothing);
    });
  });

  group('InfoTabBar', () {
    testWidgets('lays out its three tabs without errors', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 375,
            height: 500,
            child: InfoTabBar(
              pages: [for (final name in ['app', 'device', 'network']) Text(name)],
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.byType(Tab), findsNWidgets(3));
      expect(find.text('device'), findsOneWidget); // opens on the middle tab

      await tester.tap(find.byIcon(Icons.network_check));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('network'), findsOneWidget);
    });
  });

  group('BatteryGauge', () {
    // The liquid wave animates forever, so pump a fixed time instead of
    // pumpAndSettle.
    testWidgets('says when there is no reading', (tester) async {
      await tester.pumpWidget(_host(const BatteryGauge(reading: null)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('--'), findsOneWidget);
      expect(find.text('Battery info not available'), findsOneWidget);
    });

    testWidgets('shows level, health and charging details', (tester) async {
      await tester.pumpWidget(_host(const BatteryGauge(
        reading: BatteryReading(
          level: 80,
          health: 'good',
          voltageMv: 4200,
          isCharging: true,
          chargeMah: 5000,
        ),
      )));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('Good (4200 mV)'), findsOneWidget);
      expect(find.text('Charging (5000 mAh)'), findsOneWidget);
    });

    testWidgets('leaves out details the platform does not give', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const BatteryGauge(
        reading: BatteryReading(level: 42, isCharging: false),
      )));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('42%'), findsOneWidget);
      expect(find.text('Discharging'), findsOneWidget);
    });
  });

  group('BatteryHeader', () {
    testWidgets('fits a landscape desktop window and leaves room for tabs', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Full and plugged in: the platform leaves isCharging out.
      final store = BatteryStore(
        read: () async => const BatteryReading(level: 100),
      );
      await store.refresh();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              BatteryHeader(store: store),
              const Expanded(child: SizedBox.expand()),
            ],
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(BatteryHeader)).height,
        lessThanOrEqualTo(720 * 0.45 + 40),
      );
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Charging'), findsNothing);
      expect(find.text('Discharging'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });
  });
}

import 'package:device_info/app/common/widgets/app_widgets/info_widget.dart';
import 'package:device_info/app/modules/home/infos/performance_page.dart';
import 'package:device_info/app/modules/home/infos/usage_info_page.dart';
import 'package:device_info/app/modules/home/stores/battery_store.dart';
import 'package:device_info/app/modules/home/stores/performance_focus.dart';
import 'package:device_info/app/modules/home/stores/usage_store.dart';
import 'package:device_info/app/modules/home/views/home_view.dart';
import 'package:device_info/app/theme.dart';
import 'package:device_info/resources/app_colors.dart';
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

    testWidgets('adds a titled card for each section that has rows', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const InfoWidget(
            title: 'Overview',
            map: {'Device': 'Pixel 9'},
            sections: {
              'Hardware': {'Board': 'tokay'},
              'Loading': {},
            },
          ),
        ),
      );
      expect(find.byType(Card), findsNWidgets(2));
      expect(find.text('Loading'), findsNothing);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Overview'), lessThan(top('Device')));
      expect(top('Device'), lessThan(top('Hardware')));
      expect(top('Hardware'), lessThan(top('Board')));
    });

    testWidgets('shows the sections that have loaded before the first card', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const InfoWidget(
            title: 'Overview',
            map: {},
            sections: {
              'Hardware': {'Board': 'tokay'},
            },
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Overview'), findsNothing);
      expect(find.text('Board'), findsOneWidget);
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
    testWidgets(
      'lays out its four labelled tabs, scrolling on a narrow phone without errors',
      (tester) async {
        await tester.pumpWidget(
          _host(
            InfoTabBar(
              pages: [
                for (final name in [
                  'device',
                  'network',
                  'performance',
                  'usage',
                ])
                  Text(name),
              ],
            ),
            size: const Size(320, 500),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(Tab), findsNWidgets(4));
        for (final label in ['Device', 'Network', 'Performance', 'Usage']) {
          expect(find.text(label), findsOneWidget);
        }
        expect(find.text('device'), findsOneWidget); // opens on the first tab

        await tester.tap(find.text('Network'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('network'), findsOneWidget);
      },
    );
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

    testWidgets('keeps the header on top, with or without a reading', (
      tester,
    ) async {
      useTallView(tester);
      for (final reading in [null, const UsageReading(), reading]) {
        await tester.pumpWidget(
          _host(
            UsageView(
              reading: reading,
              header: const Text('battery'),
              padding: EdgeInsets.zero,
            ),
            size: const Size(360, 1400),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getTopLeft(find.text('battery')), Offset.zero);
      }
      expect(
        tester.getTopLeft(find.widgetWithText(UsageMeter, 'CPU')).dy,
        greaterThan(tester.getBottomLeft(find.text('battery')).dy),
      );
    });

    testWidgets('shows only the meters, or only the apps, when asked', (
      tester,
    ) async {
      useTallView(tester);
      await tester.pumpWidget(
        _host(
          const UsageView(reading: reading, showApps: false),
          size: const Size(360, 1400),
        ),
      );
      expect(find.byType(UsageMeter), findsNWidgets(4));
      expect(find.byType(AppUsageCard), findsNothing);

      await tester.pumpWidget(
        _host(
          const UsageView(reading: reading, showMeters: false, appLimit: 1),
          size: const Size(800, 1400),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(UsageMeter), findsNothing);
      expect(find.text('chrome (14)'), findsOneWidget);
      expect(find.text('explorer'), findsNothing); // past the limit

      // Nothing to list, as on a system that reports no processes.
      await tester.pumpWidget(
        _host(
          const UsageView(
            reading: UsageReading(cpuReported: true, cores: 4),
            showMeters: false,
          ),
        ),
      );
      expect(find.text('Usage figures are not available here'), findsOneWidget);
    });

    testWidgets(
      'keeps CPU, GPU and RAM in one card, and the disks in another',
      (tester) async {
        useTallView(tester);
        const twoDisks = UsageReading(
          cpuPercent: 37.4,
          cpuReported: true,
          volumes: [
            VolumeUsage(name: 'C:', totalBytes: 500 << 30, freeBytes: 25 << 30),
            VolumeUsage(
              name: 'D:',
              totalBytes: 900 << 30,
              freeBytes: 450 << 30,
            ),
          ],
        );
        await tester.pumpWidget(
          _host(
            const UsageView(reading: twoDisks),
            size: const Size(360, 1400),
          ),
        );
        expect(find.byType(UsageMeterCard), findsNWidgets(2));
        final system = find.widgetWithText(UsageMeterCard, 'CPU');
        final storage = find.widgetWithText(UsageMeterCard, 'Storage (C:)');
        expect(
          find.descendant(of: storage, matching: find.text('Storage (D:)')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: storage, matching: find.byType(UsageMeter)),
          findsNWidgets(2),
        );
        for (final title in ['CPU', 'GPU', 'RAM']) {
          expect(
            find.descendant(of: system, matching: find.text(title)),
            findsOneWidget,
          );
        }
        expect(
          find.descendant(of: system, matching: find.text('Storage (C:)')),
          findsNothing,
        );
        // In that order, top to bottom.
        double top(String title) => tester
            .getTopLeft(find.descendant(of: system, matching: find.text(title)))
            .dy;
        expect(top('CPU'), lessThan(top('GPU')));
        expect(top('GPU'), lessThan(top('RAM')));
      },
    );

    testWidgets('puts the meter cards two to a row when wide', (tester) async {
      useTallView(tester);
      await tester.pumpWidget(
        _host(const UsageView(reading: reading), size: const Size(800, 1400)),
      );
      expect(tester.takeException(), isNull);
      final system = tester.getRect(find.widgetWithText(UsageMeterCard, 'CPU'));
      final disk = tester.getRect(
        find.widgetWithText(UsageMeterCard, 'Storage (C:)'),
      );
      expect(system.top, disk.top);
      expect(system.right, lessThan(disk.left));
      expect(system.height, disk.height);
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

  testWidgets('InfoTabBar calls the last tab "Running" without the meters', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        InfoTabBar(
          usageMeters: false,
          pages: [
            for (final name in ['device', 'network', 'performance', 'usage'])
              Text(name),
          ],
        ),
        size: const Size(600, 500),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(Tab), findsNWidgets(4));
    expect(find.text('Usage'), findsNothing);
    expect(find.text('device'), findsOneWidget);
    await tester.tap(find.text('Running'));
    await tester.pumpAndSettle();
    expect(find.text('usage'), findsOneWidget);
  });

  group('opening the performance tab from a meter', () {
    testWidgets('a tap on CPU, GPU or RAM asks for its graph', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final asked = <String>[];
      await tester.pumpWidget(
        _host(
          UsageView(
            reading: const UsageReading(
              cpuPercent: 37.4,
              cpuReported: true,
              gpuPercent: 4.2,
              memory: MemoryUsage(
                totalBytes: 16 << 30,
                availableBytes: 4 << 30,
              ),
              volumes: [
                VolumeUsage(totalBytes: 500 << 30, freeBytes: 25 << 30),
              ],
            ),
            onOpenPerformance: asked.add,
          ),
          size: const Size(360, 1400),
        ),
      );
      for (final title in ['CPU', 'GPU', 'RAM', 'Storage']) {
        await tester.tap(find.text(title));
      }
      // Storage has no graph to open.
      expect(asked, [
        PerformanceFocus.cpu,
        PerformanceFocus.gpu,
        PerformanceFocus.memory,
      ]);
    });

    testWidgets('a meter without a figure does not open anything', (
      tester,
    ) async {
      final asked = <String>[];
      await tester.pumpWidget(
        _host(
          UsageView(
            reading: const UsageReading(cpuReported: true, cores: 8),
            onOpenPerformance: asked.add,
          ),
          size: const Size(360, 400),
        ),
      );
      await tester.tap(find.text('GPU'));
      await tester.tap(find.text('RAM'));
      expect(asked, isEmpty);
    });

    testWidgets('the tab bar switches to the performance tab when asked', (
      tester,
    ) async {
      final focus = PerformanceFocus();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _host(
          InfoTabBar(
            performanceFocus: focus,
            pages: [
              for (final name in ['device', 'network', 'performance', 'usage'])
                Text(name),
            ],
          ),
          size: const Size(600, 500),
        ),
      );
      expect(find.text('device'), findsOneWidget);

      // The tab's own selector picking a resource does not move the tabs.
      focus.select(PerformanceFocus.gpu);
      await tester.pumpAndSettle();
      expect(find.text('device'), findsOneWidget);

      focus.open(PerformanceFocus.memory);
      await tester.pumpAndSettle();
      expect(find.text('performance'), findsOneWidget);
      expect(focus.resource, PerformanceFocus.memory);

      // Asking again for the same one from another tab opens it again.
      await tester.tap(find.text('Network'));
      await tester.pumpAndSettle();
      focus.open(PerformanceFocus.memory);
      await tester.pumpAndSettle();
      expect(find.text('performance'), findsOneWidget);
    });

    testWidgets('the performance view shows the resource it is given', (
      tester,
    ) async {
      const reading = UsageReading(
        cpuPercent: 10,
        cpuReported: true,
        gpuPercent: 5,
        memory: MemoryUsage(totalBytes: 16 << 30, availableBytes: 4 << 30),
      );
      final picked = <String>[];
      Widget view(String selected) => _host(
        PerformanceView(
          history: const [reading],
          selected: selected,
          onSelected: picked.add,
        ),
        size: const Size(700, 600),
      );
      await tester.pumpWidget(view(PerformanceFocus.memory));
      expect(find.text('Memory in use'), findsOneWidget);
      await tester.pumpWidget(view(PerformanceFocus.cpu));
      expect(find.text('% Utilisation'), findsOneWidget);

      await tester.tap(find.text('GPU'));
      expect(picked, [PerformanceFocus.gpu]);
    });
  });

  group('AppUsageCard', () {
    const apps = [
      AppUsage(name: 'beta', cpuPercent: 5, memoryBytes: 300 << 20),
      AppUsage(name: 'Alpha', cpuPercent: 20, memoryBytes: 100 << 20),
      AppUsage(name: 'gamma', cpuPercent: 1, memoryBytes: 900 << 20),
    ];

    Future<void> pump(WidgetTester tester, {int limit = 8}) =>
        tester.pumpWidget(
          _host(
            SingleChildScrollView(
              child: AppUsageCard(apps: apps, allApps: true, limit: limit),
            ),
            size: const Size(500, 500),
          ),
        );

    /// The app names, top to bottom.
    List<String> order(WidgetTester tester) {
      final names = [
        for (final name in ['Alpha', 'beta', 'gamma'])
          if (find.text(name).evaluate().isNotEmpty) name,
      ];
      names.sort(
        (a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy),
      );
      return names;
    }

    testWidgets('starts with the most CPU first', (tester) async {
      await pump(tester);
      expect(order(tester), ['Alpha', 'beta', 'gamma']);
      expect(find.text('3 of 3 running, by most CPU'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
    });

    testWidgets(
      'sorts by the heading tapped, and turns round on a second tap',
      (tester) async {
        await pump(tester);
        await tester.tap(find.text('Memory'));
        await tester.pump();
        expect(order(tester), ['gamma', 'beta', 'Alpha']);
        expect(find.text('3 of 3 running, by most memory'), findsOneWidget);

        await tester.tap(find.text('Memory'));
        await tester.pump();
        expect(order(tester), ['Alpha', 'beta', 'gamma']);
        expect(find.text('3 of 3 running, by least memory'), findsOneWidget);
        expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);

        await tester.tap(find.text('CPU'));
        await tester.pump();
        expect(order(tester), ['Alpha', 'beta', 'gamma']);
        await tester.tap(find.text('CPU'));
        await tester.pump();
        expect(order(tester), ['gamma', 'beta', 'Alpha']);
      },
    );

    testWidgets('sorts names A to Z whatever their case, then Z to A', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('CPU'));
      await tester.pump(); // least CPU first: gamma, beta, Alpha
      await tester.tap(find.text('App'));
      await tester.pump();
      expect(order(tester), ['Alpha', 'beta', 'gamma']);
      expect(find.text('3 of 3 running, by name'), findsOneWidget);
      await tester.tap(find.text('App'));
      await tester.pump();
      expect(order(tester), ['gamma', 'beta', 'Alpha']);
      expect(find.text('3 of 3 running, by name, Z to A'), findsOneWidget);
    });

    testWidgets('sorts before it cuts the list short', (tester) async {
      await pump(tester, limit: 1);
      expect(order(tester), ['Alpha']);
      await tester.tap(find.text('Memory'));
      await tester.pump();
      expect(order(tester), ['gamma']);
      expect(find.text('1 of 3 running, by most memory'), findsOneWidget);
    });
  });

  group('PerformanceView', () {
    UsageReading at(double cpu, {double? gpu = 5}) => UsageReading(
      cpuPercent: cpu,
      cpuReported: true,
      cores: 24,
      gpuPercent: gpu,
      cpuName: 'Example CPU 9000',
      memory: const MemoryUsage(
        totalBytes: 32 * 1024 * 1024 * 1024,
        availableBytes: 8 * 1024 * 1024 * 1024,
      ),
      volumes: const [
        VolumeUsage(name: 'C:', totalBytes: 1000 << 30, freeBytes: 250 << 30),
      ],
      stats: const {
        UsageStat.processCount: 312,
        UsageStat.threadCount: 5120,
        UsageStat.uptimeSeconds: 27832,
        UsageStat.cpuBaseMhz: 2500,
        UsageStat.memoryCommittedBytes: 40 << 30,
        UsageStat.memoryCommitLimitBytes: 64 << 30,
      },
    );

    Future<void> pump(
      WidgetTester tester,
      List<UsageReading> history, {
      Size size = const Size(900, 700),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(PerformanceView(history: history), size: size),
      );
      expect(tester.takeException(), isNull);
    }

    testWidgets('shows a spinner until there is a reading', (tester) async {
      await pump(tester, const []);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('says so where nothing can be read', (tester) async {
      await pump(tester, const [UsageReading()]);
      expect(
        find.text('Performance figures are not available here'),
        findsOneWidget,
      );
    });

    testWidgets('offers the resources and opens on the processor', (
      tester,
    ) async {
      await pump(tester, [at(10), at(29)]);
      // In the selector, and CPU again as the page's title.
      expect(find.text('CPU'), findsNWidgets(2));
      for (final title in ['Memory', 'GPU']) {
        expect(find.text(title), findsOneWidget);
      }
      // Disks are on the usage meters, not here.
      expect(find.textContaining('Disk'), findsNothing);
      // The latest load: in the selector, and among the figures.
      expect(find.text('29%'), findsNWidgets(2));
      expect(find.text('75%'), findsOneWidget); // memory in use
      expect(find.text('5.0%'), findsOneWidget); // GPU
      expect(find.text('Example CPU 9000'), findsOneWidget);
      expect(find.text('% Utilisation'), findsOneWidget);
      expect(find.text('120 seconds'), findsOneWidget);
      expect(find.text('Processes'), findsOneWidget);
      expect(find.text('312'), findsOneWidget);
      expect(find.text('5120'), findsOneWidget);
      expect(find.text('Up time'), findsOneWidget);
      expect(find.text('0:07:43:52'), findsOneWidget);
      expect(find.text('Base speed'), findsOneWidget);
      expect(find.byType(UsageGraph), findsOneWidget);
    });

    testWidgets('shows the picked resource, and keeps it on a new reading', (
      tester,
    ) async {
      await pump(tester, [at(10)]);
      await tester.tap(find.text('Memory'));
      await tester.pump();
      expect(find.text('Memory in use'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);
      expect(find.text('8 GB'), findsOneWidget);
      expect(find.text('Committed'), findsOneWidget);
      expect(find.text('40 GB of 64 GB'), findsOneWidget);
      expect(find.text('Up time'), findsNothing);

      await pump(tester, [at(10), at(20)]);
      expect(find.text('Memory in use'), findsOneWidget);
    });

    testWidgets('leaves the GPU out where no reading has a load', (
      tester,
    ) async {
      await pump(tester, [at(10, gpu: null)]);
      expect(find.text('GPU'), findsNothing);
    });

    testWidgets('puts the selector at the bottom right', (tester) async {
      // The test font is wider than a real one, so not phone-narrow here.
      for (final size in [const Size(900, 700), const Size(480, 700)]) {
        await pump(tester, [at(10), at(29)], size: size);
        final selector = tester.getRect(find.byType(SegmentedButton<String>));
        expect(
          selector.top,
          greaterThan(tester.getRect(find.byType(UsageGraph)).bottom),
        );
        expect(selector.bottom, closeTo(size.height - 16, 1));
        expect(selector.right, closeTo(size.width - 16, 1));
      }
    });
  });

  group('BatteryCard', () {
    // The liquid wave animates forever, so pump a fixed time instead of
    // pumpAndSettle.
    Future<void> pumpCard(WidgetTester tester, BatteryReading? reading) async {
      await tester.pumpWidget(
        _host(
          BatteryCard(reading: reading),
          // As narrow as the side panel of a wide window.
          size: const Size(360, 400),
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

    testWidgets('puts the gauge beside the details', (tester) async {
      await pumpCard(tester, const BatteryReading(level: 60));
      expect(
        tester.getTopRight(find.byType(BatteryGauge)).dx,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(BatteryDetails)).dx),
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
              battery: const BatteryCard(reading: BatteryReading(level: 100)),
              side: (battery) => ListView(
                children: [
                  battery,
                  const Text('usage', key: Key('usage')),
                ],
              ),
              info: (withUsage) => SizedBox.expand(
                key: const Key('info'),
                child: Text(withUsage ? 'usage tab' : 'running tab'),
              ),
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
      // Usage is one of the tabs, not a panel.
      expect(find.text('usage tab'), findsOneWidget);
      expect(find.byKey(const Key('usage')), findsNothing);
    });

    testWidgets('puts the battery, with the usage below it, beside the info '
        'in a wide window', (tester) async {
      await pumpLayout(tester, const Size(1280, 720));
      final battery = tester.getRect(find.byType(BatteryCard));
      final info = tester.getRect(find.byKey(const Key('info')));
      expect(battery.right, lessThanOrEqualTo(info.left));
      expect(battery.width, HomeLayout.sideWidth);
      expect(info.height, greaterThan(650));
      final usage = tester.getRect(find.byKey(const Key('usage')));
      expect(usage.top, greaterThanOrEqualTo(battery.bottom));
      expect(usage.right, lessThanOrEqualTo(info.left));
      expect(find.text('running tab'), findsOneWidget);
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
        // Near-black behind everything, and lighter cards, in dark mode only.
        expect(
          theme.scaffoldBackgroundColor == AppColors.darkBackground,
          brightness == Brightness.dark,
        );
        expect(
          theme.cardTheme.color == AppColors.darkCard,
          brightness == Brightness.dark,
        );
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

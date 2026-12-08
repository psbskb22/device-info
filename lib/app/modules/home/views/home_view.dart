import 'package:device_info/app/common/functions/essential_functions/essentail_functions.dart';
import 'package:device_info/app/modules/home/infos/device_info_page.dart';
import 'package:device_info/app/modules/home/infos/network_info_page.dart';
import 'package:device_info/app/modules/home/infos/performance_page.dart';
import 'package:device_info/app/modules/home/infos/usage_info_page.dart';
import 'package:device_info/app/modules/home/stores/battery_store.dart';
import 'package:device_info/app/modules/home/stores/performance_focus.dart';
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:liquid_progress_indicator_v2/liquid_progress_indicator.dart';
import 'package:material_ui/material_ui.dart';

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final battery = JustDi.get<BatteryStore>();
    return Scaffold(
      // No title bar: the window or the launcher already names the app.
      body: SafeArea(
        child: HomeLayout(
          battery: SignalBuilder<BatteryReading?>(
            signal: battery.reading,
            builder: (context, reading, _) => BatteryCard(reading: reading),
          ),
          side: (battery) => UsageInfoPage(
            header: battery,
            padding: const EdgeInsets.only(bottom: 24),
            showApps: false,
          ),
          info: (withMeters) => InfoTabBar(
            usageMeters: withMeters,
            performanceFocus: JustDi.get<PerformanceFocus>(),
          ),
        ),
      ),
    );
  }
}

/// On phones: the battery above the info tabs, with usage as one of the
/// tabs. In wide windows (tablets, desktop, browsers): a side panel with the
/// battery and the usage meters below it, beside the tabs, where the last
/// one lists the running apps.
class HomeLayout extends StatelessWidget {
  const HomeLayout({
    super.key,
    required this.battery,
    required this.side,
    required this.info,
  });

  final Widget battery;

  /// Builds the side panel of a wide window around the [battery]: it scrolls
  /// with what the panel adds below it.
  final Widget Function(Widget battery) side;

  /// Builds the info tabs; `withMeters` is false when the side panel already
  /// shows the usage meters.
  final Widget Function(bool withMeters) info;

  /// From this width the battery and usage move into a side panel.
  static const wideWidth = 840.0;

  /// How wide the side panel is.
  static const sideWidth = 360.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < wideWidth) {
          return Column(
            children: [
              Padding(
                // The same gap above as at the sides.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: battery,
              ),
              Expanded(child: info(true)),
            ],
          );
        }
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Padding(
              // The same gap above as at the sides.
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: sideWidth, child: side(battery)),
                  const SizedBox(width: 24),
                  Expanded(child: info(false)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The battery's level, state and details: the gauge beside the text.
class BatteryCard extends StatelessWidget {
  const BatteryCard({super.key, required this.reading});

  /// `null` while the first reading loads, and on platforms without one.
  final BatteryReading? reading;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            BatteryGauge(reading: reading, size: 104),
            const SizedBox(width: 20),
            Expanded(child: BatteryDetails(reading: reading)),
          ],
        ),
      ),
    );
  }
}

/// The liquid circle that fills with the charge level.
class BatteryGauge extends StatelessWidget {
  const BatteryGauge({super.key, required this.reading, required this.size});

  final BatteryReading? reading;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reading = this.reading;
    return SizedBox.square(
      dimension: size,
      child: LiquidCircularProgressIndicator(
        value: (reading?.level ?? 0) / 100,
        valueColor: AlwaysStoppedAnimation(scheme.primaryContainer),
        backgroundColor: scheme.surfaceContainerHighest,
        borderColor: scheme.primary,
        borderWidth: size / 40,
        direction: Axis.vertical,
        center: SizedBox(
          width: size * 0.6,
          child: FittedBox(
            child: Text(
              reading == null ? '--' : '${reading.level}%',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The battery's state and its health, voltage and charge.
class BatteryDetails extends StatelessWidget {
  const BatteryDetails({super.key, required this.reading});

  final BatteryReading? reading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reading = this.reading;

    final (IconData icon, String state) = switch (reading?.isCharging) {
      _ when reading == null => (
        Icons.battery_unknown_rounded,
        'Battery info not available',
      ),
      true => (Icons.battery_charging_full_rounded, 'Charging'),
      false => (Icons.battery_std_rounded, 'Discharging'),
      // Plugged in but not charging, usually because it is full.
      null => (Icons.power_rounded, 'Plugged in'),
    };
    final health = reading?.health?.idToTitle();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: scheme.primary),
            const SizedBox(width: 6),
            Text('Battery', style: theme.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          state,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (reading != null) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (health != null)
                _Pill(icon: Icons.favorite_outline_rounded, text: health),
              if (reading.voltageMv case final voltage?)
                _Pill(icon: Icons.bolt_rounded, text: '$voltage mV'),
              if (reading.chargeMah case final charge?)
                _Pill(icon: Icons.battery_5_bar_rounded, text: '$charge mAh'),
            ],
          ),
        ],
      ],
    );
  }
}

/// A small tinted label for one battery detail.
class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: scheme.onSecondaryContainer),
          const SizedBox(width: 4),
          Text(
            text,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: scheme.onSecondaryContainer),
          ),
        ],
      ),
    );
  }
}

class InfoTabBar extends StatelessWidget {
  const InfoTabBar({
    super.key,
    this.usageMeters = true,
    this.pages,
    this.performanceFocus,
  });

  /// Each [PerformanceFocus.open] brings the performance tab forward.
  final PerformanceFocus? performanceFocus;

  /// Where the performance page is in the tab order.
  static const performanceIndex = 2;

  /// The device, network, performance and usage pages, in tab order
  /// (exactly four). Tests pass stand-ins.
  final List<Widget>? pages;

  /// Whether the last tab has the usage meters, and is called "Usage". Wide
  /// windows show the meters in the side panel, so there it only lists the
  /// running apps, and is called "Running".
  final bool usageMeters;

  /// Below this width the tabs scroll sideways instead of sharing the width,
  /// so the labels stay whole.
  static const scrollBelowWidth = 400.0;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (Icons.devices_rounded, 'Device'),
      (Icons.wifi_rounded, 'Network'),
      (Icons.monitor_heart_outlined, 'Performance'),
      usageMeters
          ? (Icons.speed_rounded, 'Usage')
          : (Icons.list_alt_rounded, 'Running'),
    ];
    final pages =
        this.pages ??
        [
          const DeviceInfoPage(),
          const NetworkInfoPage(),
          const PerformancePage(),
          // With room to spare, the apps tab lists more of them.
          usageMeters
              ? const UsageInfoPage()
              : const UsageInfoPage(showMeters: false, appLimit: 20),
        ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final scroll = constraints.maxWidth < scrollBelowWidth;
              return TabBar(
                isScrollable: scroll,
                tabAlignment: scroll ? TabAlignment.center : null,
                tabs: [
                  // Icon above label, to keep the tabs narrow.
                  for (final (icon, label) in tabs)
                    Tab(icon: Icon(icon), text: label),
                ],
              );
            },
          ),
          Expanded(child: TabBarView(children: pages)),
          if (performanceFocus case final focus?)
            _PerformanceOpener(focus: focus, index: performanceIndex),
        ],
      ),
    );
  }
}

/// Switches the tabs around it to the performance tab whenever something
/// calls [PerformanceFocus.open]. Shows nothing itself.
class _PerformanceOpener extends StatefulWidget {
  const _PerformanceOpener({required this.focus, required this.index});

  final PerformanceFocus focus;
  final int index;

  @override
  State<_PerformanceOpener> createState() => _PerformanceOpenerState();
}

class _PerformanceOpenerState extends State<_PerformanceOpener> {
  late int _opened = widget.focus.openCount;

  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    widget.focus.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    // Picking a resource in the tab's own selector is not a request to open.
    if (widget.focus.openCount == _opened) return;
    _opened = widget.focus.openCount;
    DefaultTabController.of(context).animateTo(widget.index);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

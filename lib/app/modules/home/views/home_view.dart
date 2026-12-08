import 'package:device_info/app/common/functions/essential_functions/essentail_functions.dart';
import 'package:device_info/app/modules/home/infos/application_info_page.dart';
import 'package:device_info/app/modules/home/infos/device_info_page.dart';
import 'package:device_info/app/modules/home/infos/network_info_page.dart';
import 'package:device_info/app/modules/home/infos/usage_info_page.dart';
import 'package:device_info/app/modules/home/stores/battery_store.dart';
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
      appBar: AppBar(title: const Text('Device Info')),
      body: SafeArea(
        top: false,
        child: HomeLayout(
          battery: (vertical) => SignalBuilder<BatteryReading?>(
            signal: battery.reading,
            builder: (context, reading, _) =>
                BatteryCard(reading: reading, vertical: vertical),
          ),
          info: const InfoTabBar(),
        ),
      ),
    );
  }
}

/// Puts the battery above the info tabs on phones, and beside them in wide
/// windows (tablets, desktop, browsers).
class HomeLayout extends StatelessWidget {
  const HomeLayout({super.key, required this.battery, required this.info});

  /// Builds the battery card; `vertical` is true for the side panel.
  final Widget Function(bool vertical) battery;
  final Widget info;

  /// From this width the battery moves into a side panel.
  static const wideWidth = 840.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < wideWidth) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: battery(false),
              ),
              Expanded(child: info),
            ],
          );
        }
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 320,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: battery(true),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(child: info),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The battery's level, state and details.
class BatteryCard extends StatelessWidget {
  const BatteryCard({super.key, required this.reading, this.vertical = false});

  /// `null` while the first reading loads, and on platforms without one.
  final BatteryReading? reading;

  /// Gauge above the details, for the side panel; otherwise side by side.
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final gauge = BatteryGauge(reading: reading, size: vertical ? 200 : 104);
    final details = BatteryDetails(reading: reading, centered: vertical);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(vertical ? 24 : 16),
        child: vertical
            ? Column(children: [gauge, const SizedBox(height: 20), details])
            : Row(
                children: [
                  gauge,
                  const SizedBox(width: 20),
                  Expanded(child: details),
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
  const BatteryDetails({
    super.key,
    required this.reading,
    this.centered = false,
  });

  final BatteryReading? reading;
  final bool centered;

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
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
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
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (reading != null) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: centered ? WrapAlignment.center : WrapAlignment.start,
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
    this.pages = const [
      ApplicationInfoPage(),
      DeviceInfoPage(),
      NetworkInfoPage(),
      UsageInfoPage(),
    ],
  });

  /// The app, device, network and usage pages, in tab order (exactly
  /// four). Tests pass stand-ins.
  final List<Widget> pages;

  static const _tabs = [
    (Icons.apps_rounded, 'App'),
    (Icons.devices_rounded, 'Device'),
    (Icons.wifi_rounded, 'Network'),
    (Icons.speed_rounded, 'Usage'),
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      initialIndex: 1,
      length: _tabs.length,
      child: Column(
        children: [
          TabBar(
            tabs: [
              // Icon above label, so the four fit the narrowest phones.
              for (final (icon, label) in _tabs)
                Tab(icon: Icon(icon), text: label),
            ],
          ),
          Expanded(child: TabBarView(children: pages)),
        ],
      ),
    );
  }
}

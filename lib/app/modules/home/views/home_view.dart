import 'package:device_info/app/common/functions/essential_functions/essentail_functions.dart';
import 'package:device_info/app/common/widgets/essential_widgets/custom_text.dart';
import 'package:device_info/app/modules/home/infos/application_info_page.dart';
import 'package:device_info/app/modules/home/infos/device_info_page.dart';
import 'package:device_info/app/modules/home/infos/network_info_page.dart';
import 'package:device_info/app/modules/home/stores/battery_store.dart';
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:liquid_progress_indicator_v2/liquid_progress_indicator.dart';
import 'package:material_ui/material_ui.dart';

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          BatteryHeader(store: JustDi.get<BatteryStore>()),
          const Expanded(child: InfoTabBar()),
        ],
      ),
    );
  }
}

/// The tinted band at the top of the home screen holding the [BatteryGauge].
class BatteryHeader extends StatelessWidget {
  const BatteryHeader({super.key, required this.store});

  final BatteryStore store;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withValues(alpha: 0.3),
      ),
      child: SafeArea(
        child: Center(
          // A square as wide as a desktop or browser window would be taller
          // than the window, so it is also capped by the height.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.45,
            ),
            child: AspectRatio(
              aspectRatio: 1,
              child: SignalBuilder<BatteryReading?>(
                signal: store.reading,
                builder: (context, reading, _) =>
                    BatteryGauge(reading: reading),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The liquid battery circle at the top of the home screen.
class BatteryGauge extends StatelessWidget {
  const BatteryGauge({super.key, required this.reading});

  /// `null` while the first reading loads, and on platforms without one.
  final BatteryReading? reading;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).primaryColor;
    final faint = Colors.black.withValues(alpha: 0.2);
    final reading = this.reading;

    final List<String> details;
    if (reading == null) {
      details = const ['Battery info not available'];
    } else {
      final health = reading.health?.idToTitle();
      final charging = switch (reading.isCharging) {
        true => 'Charging',
        false => 'Discharging',
        null => null,
      };
      details = [
        if (health != null)
          reading.voltageMv == null
              ? health
              : '$health (${reading.voltageMv} mV)',
        if (charging != null)
          reading.chargeMah == null
              ? charging
              : '$charging (${reading.chargeMah} mAh)',
      ];
    }

    return LiquidCircularProgressIndicator(
      value: (reading?.level ?? 0) / 100,
      valueColor: AlwaysStoppedAnimation(primary),
      backgroundColor: Colors.white,
      borderColor: primary,
      borderWidth: 10,
      direction: Axis.vertical,
      center: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CustomText(
            reading == null ? '--' : '${reading.level}%',
            fontSize: 80,
            fontWeight: FontWeight.w900,
            color: faint,
          ),
          for (final (index, line) in details.indexed)
            CustomText(
              line,
              fontSize: index == 0 ? 20 : 15,
              fontWeight: FontWeight.w900,
              color: faint,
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
    ],
  });

  /// The app, device and network pages, in tab order (exactly three).
  /// Tests pass stand-ins.
  final List<Widget> pages;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      initialIndex: 1,
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor:
              Theme.of(context).primaryColor.withValues(alpha: 0.3),
          elevation: 0,
          toolbarHeight: 32,
          automaticallyImplyLeading: false,
          bottom: const TabBar(
            indicatorWeight: 6,
            // Material 3 sizes the indicator to the icon by default, which
            // is narrower than the 64px of padding below and throws.
            indicatorSize: TabBarIndicatorSize.tab,
            padding: EdgeInsets.only(bottom: 16),
            indicatorPadding: EdgeInsets.only(left: 32, right: 32),
            tabs: <Widget>[
              Tab(icon: Icon(Icons.settings_applications)),
              Tab(icon: Icon(Icons.device_hub)),
              Tab(icon: Icon(Icons.network_check)),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[
            for (final page in pages) Center(child: page),
          ],
        ),
      ),
    );
  }
}

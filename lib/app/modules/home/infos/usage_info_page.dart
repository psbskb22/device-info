import 'dart:async';

import 'package:device_info/api/screen_time_api.dart';
import 'package:device_info/app/common/functions/info_format.dart';
import 'package:device_info/app/modules/home/infos/screen_time_card.dart';
import 'package:device_info/app/modules/home/stores/usage_store.dart';
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

/// The usage tab: live CPU, GPU, memory, storage and app usage. It polls
/// only while it is on screen.
class UsageInfoPage extends StatefulWidget {
  const UsageInfoPage({super.key});

  @override
  State<UsageInfoPage> createState() => _UsageInfoPageState();
}

class _UsageInfoPageState extends State<UsageInfoPage> {
  final UsageStore _store = JustDi.get<UsageStore>();

  ScreenTimeAccess _access = ScreenTimeAccess.notSupported;
  List<AppScreenTime> _screenTime = const [];

  /// Reads the screen time again when the person comes back from the usage
  /// access settings, and once a minute while the tab is open.
  late final AppLifecycleListener _lifecycle;
  Timer? _screenTimeTimer;

  @override
  void initState() {
    super.initState();
    _store.start();
    _lifecycle = AppLifecycleListener(onResume: _readScreenTime);
    _screenTimeTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _readScreenTime(),
    );
    _readScreenTime();
  }

  @override
  void dispose() {
    _screenTimeTimer?.cancel();
    _lifecycle.dispose();
    _store.stop();
    super.dispose();
  }

  Future<void> _readScreenTime() async {
    final access = await ScreenTimeApi.status();
    final apps = access == ScreenTimeAccess.granted
        ? await ScreenTimeApi.today()
        : const <AppScreenTime>[];
    if (!mounted) return;
    setState(() {
      _access = access;
      _screenTime = apps;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder<UsageReading?>(
      signal: _store.reading,
      builder: (context, reading, _) => UsageView(
        reading: reading,
        footer: _access == ScreenTimeAccess.notSupported
            ? null
            : ScreenTimeCard(
                access: _access,
                apps: _screenTime,
                onAllow: ScreenTimeApi.openSettings,
              ),
      ),
    );
  }
}

/// Lays out one [UsageReading]: a meter for each resource, then the apps.
class UsageView extends StatelessWidget {
  const UsageView({super.key, required this.reading, this.footer});

  /// `null` while the first reading loads.
  final UsageReading? reading;

  /// Scrolls with the list, below the apps.
  final Widget? footer;

  /// From this width the meters sit two to a row.
  static const twoColumnWidth = 560.0;

  @override
  Widget build(BuildContext context) {
    final reading = this.reading;
    if (reading == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (reading.isEmpty) {
      return const _Unavailable();
    }

    final cores = reading.cores;
    final frequency = reading.cpuFrequencyMhz;
    final memory = reading.memory;
    final meters = [
      UsageMeter(
        icon: Icons.memory_rounded,
        title: 'CPU',
        percent: reading.cpuPercent,
        caption: [
          if (cores != null) cores == 1 ? '1 core' : '$cores cores',
          if (frequency != null) '${(frequency / 1000).toStringAsFixed(2)} GHz',
          if (!reading.cpuReported) 'load is not shared with apps here',
        ].join(' · '),
      ),
      UsageMeter(
        icon: Icons.developer_board_rounded,
        title: 'GPU',
        percent: reading.gpuPercent,
        caption: reading.gpuPercent == null
            ? 'Not reported by this device'
            : 'Busiest graphics engine',
      ),
      UsageMeter(
        icon: Icons.sd_card_rounded,
        title: 'RAM',
        percent: memory?.percent,
        caption: memory == null
            ? notAvailable
            : '${formatBytes(memory.usedBytes)} of '
                  '${formatBytes(memory.totalBytes)} used',
      ),
      for (final volume in reading.volumes)
        UsageMeter(
          icon: Icons.storage_rounded,
          title: volume.name == null ? 'Storage' : 'Storage (${volume.name})',
          percent: volume.percent,
          caption:
              '${formatBytes(volume.usedBytes)} of '
              '${formatBytes(volume.totalBytes)} used · '
              '${formatBytes(volume.freeBytes)} free',
        ),
    ];

    return SelectionArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= twoColumnWidth ? 2 : 1;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              for (var i = 0; i < meters.length; i += columns)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var j = i; j < i + columns; j++) ...[
                          if (j > i) const SizedBox(width: 12),
                          Expanded(
                            child: j < meters.length
                                ? meters[j]
                                : const SizedBox(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              if (reading.apps.isNotEmpty)
                AppUsageCard(apps: reading.apps, allApps: reading.allApps),
              if (footer case final footer?)
                Padding(padding: const EdgeInsets.only(top: 12), child: footer),
            ],
          );
        },
      ),
    );
  }
}

/// Shown where nothing can be read, as in a browser.
class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.speed_rounded,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'Usage figures are not available here',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Browsers keep CPU, memory and storage usage from web pages.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One resource: its name, how full or busy it is, and a line of detail.
class UsageMeter extends StatelessWidget {
  const UsageMeter({
    super.key,
    required this.icon,
    required this.title,
    required this.percent,
    required this.caption,
  });

  final IconData icon;
  final String title;

  /// 0–100, or `null` when there is no figure (shown as "--").
  final double? percent;
  final String caption;

  /// From here the bar turns to the error colour.
  static const highPercent = 90.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final percent = this.percent;
    final color = percent != null && percent >= highPercent
        ? scheme.error
        : scheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  percent == null ? '--' : formatPercent(percent),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: (percent ?? 0) / 100,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              color: color,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
            if (caption.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                caption,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The busiest apps with their CPU load and memory.
class AppUsageCard extends StatelessWidget {
  const AppUsageCard({
    super.key,
    required this.apps,
    required this.allApps,
    this.limit = 8,
  });

  /// Busiest first.
  final List<AppUsage> apps;

  /// Whether [apps] is every app on the system, or only this one.
  final bool allApps;

  /// How many apps to list.
  final int limit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final shown = apps.take(limit).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(Icons.apps_rounded, size: 20, color: scheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    allApps ? 'Running apps' : 'This app',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(
                allApps
                    ? 'The ${shown.length} using the most CPU, of '
                          '${apps.length} running'
                    : 'This system only lets an app see its own usage.',
                style: muted,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(child: Text('App', style: muted)),
                  _Figure(text: 'CPU', style: muted),
                  _Figure(text: 'Memory', style: muted, width: 88),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final app in shown) ...[
              const Divider(indent: 20, endIndent: 20),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        app.processCount > 1
                            ? '${app.name} (${app.processCount})'
                            : app.name,
                        style: theme.textTheme.bodyLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    _Figure(
                      text: switch (app.cpuPercent) {
                        null => '--',
                        final percent => formatPercent(percent),
                      },
                      style: theme.textTheme.bodyLarge,
                    ),
                    _Figure(
                      text: formatBytes(app.memoryBytes),
                      style: theme.textTheme.bodyLarge,
                      width: 88,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A right-aligned number column in the apps table.
class _Figure extends StatelessWidget {
  const _Figure({required this.text, required this.style, this.width = 64});

  final String text;
  final TextStyle? style;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Text(
        text,
        textAlign: TextAlign.end,
        maxLines: 1,
        style: style?.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

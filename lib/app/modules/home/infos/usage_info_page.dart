import 'dart:async';

import 'package:device_info/api/screen_time_api.dart';
import 'package:device_info/app/common/functions/info_format.dart';
import 'package:device_info/app/modules/home/infos/screen_time_card.dart';
import 'package:device_info/app/modules/home/stores/performance_focus.dart';
import 'package:device_info/app/modules/home/stores/usage_store.dart';
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

/// Live CPU, GPU, memory, storage and app usage. On phones it is one tab;
/// wide windows show the meters in the side panel and the apps in a tab. It
/// polls only while it is on screen.
class UsageInfoPage extends StatefulWidget {
  const UsageInfoPage({
    super.key,
    this.header,
    this.padding = UsageView.tabPadding,
    this.showMeters = true,
    this.showApps = true,
    this.appLimit = 8,
  });

  /// Whether to show the CPU, GPU, memory and storage meters.
  final bool showMeters;

  /// Whether to show the running apps and, on Android, the screen time.
  final bool showApps;

  /// How many running apps to list.
  final int appLimit;

  /// Scrolls with the list, above the meters: the battery in the side panel.
  final Widget? header;

  /// Around the list.
  final EdgeInsets padding;

  @override
  State<UsageInfoPage> createState() => _UsageInfoPageState();
}

class _UsageInfoPageState extends State<UsageInfoPage> {
  final UsageStore _store = JustDi.get<UsageStore>();

  ScreenTimeAccess _access = ScreenTimeAccess.notSupported;
  List<AppScreenTime> _screenTime = const [];

  /// Reads the screen time again when the person comes back from the usage
  /// access settings, and once a minute while the tab is open.
  AppLifecycleListener? _lifecycle;
  Timer? _screenTimeTimer;

  @override
  void initState() {
    super.initState();
    _store.watch();
    // The screen time belongs with the apps.
    if (!widget.showApps) return;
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
    _lifecycle?.dispose();
    _store.unwatch();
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
        header: widget.header,
        padding: widget.padding,
        showMeters: widget.showMeters,
        showApps: widget.showApps,
        appLimit: widget.appLimit,
        onOpenPerformance: JustDi.get<PerformanceFocus>().open,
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

/// Lays out one [UsageReading]: the processor, graphics and memory meters
/// in one card, the disks in another, then the apps; or only the meters, or
/// only the apps.
class UsageView extends StatelessWidget {
  const UsageView({
    super.key,
    required this.reading,
    this.header,
    this.footer,
    this.padding = tabPadding,
    this.showMeters = true,
    this.showApps = true,
    this.appLimit = 8,
    this.onOpenPerformance,
  });

  /// Called with a [PerformanceFocus] id when the CPU, GPU or RAM meter is
  /// tapped, to open its graph. Without it the meters are not tappable.
  final ValueChanged<String>? onOpenPerformance;

  /// Whether to show the CPU, GPU, memory and storage meters.
  final bool showMeters;

  /// Whether to show the running apps.
  final bool showApps;

  /// How many running apps to list.
  final int appLimit;

  /// `null` while the first reading loads.
  final UsageReading? reading;

  /// Scrolls with the list, above the meters. It shows even when there is
  /// no reading.
  final Widget? header;

  /// Scrolls with the list, below the apps.
  final Widget? footer;

  /// Around the list.
  final EdgeInsets padding;

  /// The padding of a tab's list, as on the other tabs.
  static const tabPadding = EdgeInsets.fromLTRB(16, 16, 16, 24);

  /// From this width the meter cards sit two to a row.
  static const twoColumnWidth = 560.0;

  @override
  Widget build(BuildContext context) {
    final reading = this.reading;
    final header = this.header;
    final nothing =
        reading == null ||
        reading.isEmpty ||
        // Only the apps are wanted, and there are none to list.
        (!showMeters && reading.apps.isEmpty && footer == null);
    if (reading == null || nothing) {
      final placeholder = reading == null
          ? const Center(child: CircularProgressIndicator())
          : const _Unavailable();
      if (header == null) return placeholder;
      return ListView(
        padding: padding,
        children: [
          header,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: placeholder,
          ),
        ],
      );
    }

    final cores = reading.cores;
    final frequency = reading.cpuFrequencyMhz;
    final memory = reading.memory;
    final open = onOpenPerformance;
    // One card for the processor, graphics and memory, and one for the
    // disks.
    final meters = [
      if (showMeters) ...[
        UsageMeterCard(
          meters: [
            UsageMeter(
              icon: Icons.memory_rounded,
              title: 'CPU',
              onTap: open == null ? null : () => open(PerformanceFocus.cpu),
              percent: reading.cpuPercent,
              caption: [
                if (cores != null) cores == 1 ? '1 core' : '$cores cores',
                if (frequency != null)
                  '${(frequency / 1000).toStringAsFixed(2)} GHz',
                if (!reading.cpuReported) 'load is not shared with apps here',
              ].join(' · '),
            ),
            UsageMeter(
              icon: Icons.developer_board_rounded,
              title: 'GPU',
              // The performance tab has no GPU page where none is reported.
              onTap: open == null || reading.gpuPercent == null
                  ? null
                  : () => open(PerformanceFocus.gpu),
              percent: reading.gpuPercent,
              caption: reading.gpuPercent == null
                  ? 'Not reported by this device'
                  : 'Busiest graphics engine',
            ),
            UsageMeter(
              icon: Icons.sd_card_rounded,
              title: 'RAM',
              onTap: open == null || memory == null
                  ? null
                  : () => open(PerformanceFocus.memory),
              percent: memory?.percent,
              caption: memory == null
                  ? notAvailable
                  : '${formatBytes(memory.usedBytes)} of '
                        '${formatBytes(memory.totalBytes)} used',
            ),
          ],
        ),
        if (reading.volumes.isNotEmpty)
          UsageMeterCard(
            meters: [
              for (final volume in reading.volumes)
                UsageMeter(
                  icon: Icons.storage_rounded,
                  title: volume.name == null
                      ? 'Storage'
                      : 'Storage (${volume.name})',
                  percent: volume.percent,
                  caption:
                      '${formatBytes(volume.usedBytes)} of '
                      '${formatBytes(volume.totalBytes)} used · '
                      '${formatBytes(volume.freeBytes)} free',
                ),
            ],
          ),
      ],
    ];

    return SelectionArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= twoColumnWidth ? 2 : 1;
          return ListView(
            padding: padding,
            children: [
              if (header != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: header,
                ),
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
              if (showApps && reading.apps.isNotEmpty)
                AppUsageCard(
                  apps: reading.apps,
                  allApps: reading.allApps,
                  limit: appLimit,
                ),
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

/// A card of one or more [UsageMeter]s, with a line between them.
class UsageMeterCard extends StatelessWidget {
  const UsageMeterCard({super.key, required this.meters});

  final List<UsageMeter> meters;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, meter) in meters.indexed) ...[
            if (index > 0) const Divider(indent: 20, endIndent: 20),
            // Tappable where the meter opens something.
            InkWell(
              onTap: meter.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: meter,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One resource: its name, how full or busy it is, and a line of detail.
/// Goes in a [UsageMeterCard].
class UsageMeter extends StatelessWidget {
  const UsageMeter({
    super.key,
    required this.icon,
    required this.title,
    required this.percent,
    required this.caption,
    this.onTap,
  });

  final IconData icon;
  final String title;

  /// What a tap on the meter's row of the card does; `null` for nothing.
  final VoidCallback? onTap;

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleSmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              percent == null ? '--' : formatPercent(percent),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: (percent ?? 0) / 100,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
          color: color,
          backgroundColor: scheme.surfaceContainerHighest,
        ),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            caption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// What the running apps are ordered by.
enum AppSort {
  name('name'),
  cpu('CPU'),
  memory('memory');

  const AppSort(this.label);

  /// As in "by CPU".
  final String label;
}

/// The running apps with their CPU load and memory. Tap a column's heading
/// to sort by it, and again to turn the order round.
class AppUsageCard extends StatefulWidget {
  const AppUsageCard({
    super.key,
    required this.apps,
    required this.allApps,
    this.limit = 8,
  });

  /// In any order; the card sorts them.
  final List<AppUsage> apps;

  /// Whether [apps] is every app on the system, or only this one.
  final bool allApps;

  /// How many apps to list.
  final int limit;

  @override
  State<AppUsageCard> createState() => _AppUsageCardState();
}

class _AppUsageCardState extends State<AppUsageCard> {
  AppSort _sort = AppSort.cpu;

  /// Names start at A and figures at the largest, until tapped again.
  bool _reversed = false;

  void _sortBy(AppSort sort) => setState(() {
    _reversed = sort == _sort && !_reversed;
    _sort = sort;
  });

  List<AppUsage> _sorted() {
    int byName(AppUsage a, AppUsage b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    int byCpu(AppUsage a, AppUsage b) =>
        (b.cpuPercent ?? 0).compareTo(a.cpuPercent ?? 0);
    int byMemory(AppUsage a, AppUsage b) =>
        b.memoryBytes.compareTo(a.memoryBytes);
    // Ties fall back to the other columns, so rows do not swap about.
    final order = switch (_sort) {
      AppSort.name => [byName, byCpu, byMemory],
      AppSort.cpu => [byCpu, byMemory, byName],
      AppSort.memory => [byMemory, byCpu, byName],
    };
    final sorted = [...widget.apps]
      ..sort((a, b) {
        for (final (index, compare) in order.indexed) {
          final result = compare(a, b);
          // Only the picked column turns round.
          if (result != 0) return index == 0 && _reversed ? -result : result;
        }
        return 0;
      });
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final apps = widget.apps;
    final allApps = widget.allApps;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final shown = _sorted().take(widget.limit).toList();
    final order = switch (_sort) {
      AppSort.name => _reversed ? 'by name, Z to A' : 'by name',
      _ => 'by ${_reversed ? 'least' : 'most'} ${_sort.label}',
    };
    Widget heading(AppSort sort, String text, {double? width}) => _SortHeading(
      text: text,
      style: muted,
      width: width,
      // Up for A to Z and for smallest first.
      arrowUp: sort == AppSort.name ? !_reversed : _reversed,
      selected: sort == _sort,
      onTap: () => _sortBy(sort),
    );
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
                    ? '${shown.length} of ${apps.length} running, $order'
                    : 'This system only lets an app see its own usage.',
                style: muted,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(child: heading(AppSort.name, 'App')),
                  heading(AppSort.cpu, 'CPU', width: 64),
                  heading(AppSort.memory, 'Memory', width: 88),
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

/// A column heading of the apps table that sorts by its column when tapped,
/// with an arrow while it is the one sorted by.
class _SortHeading extends StatelessWidget {
  const _SortHeading({
    required this.text,
    required this.style,
    required this.selected,
    required this.arrowUp,
    required this.onTap,
    this.width,
  });

  final String text;
  final TextStyle? style;
  final bool selected;
  final bool arrowUp;
  final VoidCallback onTap;

  /// Fixed and right-aligned for the number columns; `null` for the name.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : style?.color;
    return SizedBox(
      width: width,
      child: Tooltip(
        message: 'Sort by ${text.toLowerCase()}',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: width == null
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.end,
              children: [
                // Gives way to the arrow where the column is tight.
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: style?.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w600 : null,
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    arrowUp
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 14,
                    color: color,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

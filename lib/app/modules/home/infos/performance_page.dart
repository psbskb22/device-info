import 'package:device_info/app/common/functions/info_format.dart';
import 'package:device_info/app/modules/home/stores/performance_focus.dart';
import 'package:device_info/app/modules/home/stores/usage_store.dart';
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

/// The performance tab: a graph of the last minutes for the processor,
/// memory and graphics, with the figures below.
/// Pick a resource with the selector at the bottom. It polls only while
/// it is on screen.
class PerformancePage extends StatefulWidget {
  const PerformancePage({super.key});

  @override
  State<PerformancePage> createState() => _PerformancePageState();
}

class _PerformancePageState extends State<PerformancePage> {
  final UsageStore _store = JustDi.get<UsageStore>();

  /// Shared with the usage meters, which open this tab on a resource.
  final PerformanceFocus _focus = JustDi.get<PerformanceFocus>();

  @override
  void initState() {
    super.initState();
    _store.watch();
    _focus.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChanged);
    _store.unwatch();
    super.dispose();
  }

  void _onFocusChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return SignalBuilder<UsageReading?>(
      signal: _store.reading,
      // Each new reading is also the newest entry of the history.
      builder: (context, _, _) => PerformanceView(
        history: _store.history,
        selected: _focus.resource,
        onSelected: _focus.select,
        capacity: _store.historyLength,
        span: _store.historySpan,
      ),
    );
  }
}

/// One resource of the performance tab, with what its page shows.
class _Resource {
  const _Resource({
    required this.id,
    required this.icon,
    required this.title,
    required this.summary,
    required this.values,
    required this.stats,
    this.detail,
    this.graphLabel = '% Utilisation',
  });

  /// Stays the same between readings, so the selection can follow it.
  final String id;
  final IconData icon;
  final String title;

  /// The latest figure, under the name in the selector, such as "29%".
  final String summary;

  /// Beside the title on the page, such as the processor's model.
  final String? detail;

  /// 0–100 for each reading of the history, oldest first; `null` where a
  /// reading had no figure.
  final List<double?> values;
  final String graphLabel;

  /// Label and value pairs under the graph.
  final List<(String, String)> stats;

  double? get latest => values.isEmpty ? null : values.last;
}

/// Lays out the performance tab from the readings in [history]: the selected
/// resource's page, and below it, on the right, the selector that picks one.
class PerformanceView extends StatefulWidget {
  const PerformanceView({
    super.key,
    required this.history,
    this.selected,
    this.onSelected,
    this.capacity = 60,
    this.span = const Duration(minutes: 2),
  });

  /// Oldest first; empty while the first reading loads.
  final List<UsageReading> history;

  /// The resource to show, by id (see [PerformanceFocus]). Left out, the
  /// view keeps the choice itself.
  final String? selected;

  /// Called with the id picked in the selector.
  final ValueChanged<String>? onSelected;

  /// How many readings a full graph holds.
  final int capacity;

  /// How much time a full graph covers.
  final Duration span;

  @override
  State<PerformanceView> createState() => _PerformanceViewState();
}

class _PerformanceViewState extends State<PerformanceView> {
  String? _selected;

  List<_Resource> _resources() {
    final history = widget.history;
    final now = history.last;
    final stats = now.stats;
    String? count(String key) => stats[key]?.toString();
    String? bytes(String key) =>
        stats[key] == null ? null : formatBytes(stats[key]!);

    final cores = now.cores;
    final baseMhz = stats[UsageStat.cpuBaseMhz];
    final speedMhz = now.cpuFrequencyMhz ?? baseMhz;
    final uptime = stats[UsageStat.uptimeSeconds];
    final memory = now.memory;
    final committed = bytes(UsageStat.memoryCommittedBytes);
    final commitLimit = bytes(UsageStat.memoryCommitLimitBytes);

    String percentOrDash(double? percent) =>
        percent == null ? '--' : formatPercent(percent);
    String ghz(int mhz) => '${(mhz / 1000).toStringAsFixed(2)} GHz';

    return [
      _Resource(
        id: PerformanceFocus.cpu,
        icon: Icons.memory_rounded,
        title: 'CPU',
        summary: percentOrDash(now.cpuPercent),
        detail: now.cpuName,
        values: [for (final reading in history) reading.cpuPercent],
        stats: [
          ('Utilisation', percentOrDash(now.cpuPercent)),
          if (speedMhz != null)
            (
              now.cpuFrequencyMhz != null ? 'Speed' : 'Base speed',
              ghz(speedMhz),
            ),
          if (count(UsageStat.processCount) case final processes?)
            ('Processes', processes)
          else if (now.allApps)
            (
              'Processes',
              '${now.apps.fold(0, (sum, app) => sum + app.processCount)}',
            ),
          if (count(UsageStat.threadCount) case final threads?)
            ('Threads', threads),
          if (count(UsageStat.handleCount) case final handles?)
            ('Handles', handles),
          if (cores != null) ('Logical processors', '$cores'),
          if (uptime != null) ('Up time', formatUptime(uptime)),
          if (!now.cpuReported) ('Load', 'Not shared with apps here'),
        ],
      ),
      if (memory != null)
        _Resource(
          id: PerformanceFocus.memory,
          icon: Icons.sd_card_rounded,
          title: 'Memory',
          summary: formatPercent(memory.percent),
          detail: formatBytes(memory.totalBytes),
          graphLabel: 'Memory in use',
          values: [for (final reading in history) reading.memory?.percent],
          stats: [
            ('In use', formatBytes(memory.usedBytes)),
            ('Available', formatBytes(memory.availableBytes)),
            if (committed != null && commitLimit != null)
              ('Committed', '$committed of $commitLimit'),
            if (bytes(UsageStat.memoryCachedBytes) case final cached?)
              ('Cached', cached),
            if (bytes(UsageStat.memoryPagedPoolBytes) case final paged?)
              ('Paged pool', paged),
            if (bytes(UsageStat.memoryNonPagedPoolBytes) case final nonPaged?)
              ('Non-paged pool', nonPaged),
          ],
        ),
      // Listed once any reading had a load, so it does not come and go.
      if (history.any((reading) => reading.gpuPercent != null))
        _Resource(
          id: PerformanceFocus.gpu,
          icon: Icons.developer_board_rounded,
          title: 'GPU',
          summary: percentOrDash(now.gpuPercent),
          values: [for (final reading in history) reading.gpuPercent],
          stats: [
            ('Utilisation', percentOrDash(now.gpuPercent)),
            ('Measured', 'Busiest graphics engine'),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (widget.history.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (widget.history.last.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Performance figures are not available here',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final resources = _resources();
    final selected = resources.firstWhere(
      (resource) => resource.id == (widget.selected ?? _selected),
      orElse: () => resources.first,
    );
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: _ResourcePage(
            resource: selected,
            capacity: widget.capacity,
            span: widget.span,
          ),
        ),
        // The resources to pick from: name and latest figure only.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Align(
            alignment: Alignment.centerRight,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                segments: [
                  for (final resource in resources)
                    ButtonSegment(
                      value: resource.id,
                      label: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 4,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(resource.title),
                            Text(
                              resource.summary,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                selected: {selected.id},
                onSelectionChanged: (picked) {
                  setState(() => _selected = picked.first);
                  widget.onSelected?.call(picked.first);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The selected resource: its name, the graph and the figures.
class _ResourcePage extends StatelessWidget {
  const _ResourcePage({
    required this.resource,
    required this.capacity,
    required this.span,
  });

  final _Resource resource;
  final int capacity;
  final Duration span;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return SelectionArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Icon(resource.icon, color: scheme.primary),
              const SizedBox(width: 8),
              Text(resource.title, style: theme.textTheme.headlineSmall),
              const SizedBox(width: 16),
              if (resource.detail case final detail?)
                Expanded(
                  child: Text(
                    detail,
                    textAlign: TextAlign.end,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(resource.graphLabel, style: small),
              Text('100%', style: small),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 240,
            child: UsageGraph(
              values: resource.values,
              capacity: capacity,
              gridLines: 10,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${span.inSeconds} seconds', style: small),
              Text('0', style: small),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 32,
            runSpacing: 16,
            children: [
              for (final (label, value) in resource.stats)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: small),
                    Text(value, style: theme.textTheme.titleLarge),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A filled line graph of [values] (0–100), newest at the right edge, as a
/// task manager draws it.
class UsageGraph extends StatelessWidget {
  const UsageGraph({
    super.key,
    required this.values,
    required this.capacity,
    this.gridLines = 10,
  });

  /// Oldest first; `null` leaves a gap.
  final List<double?> values;

  /// How many values fill the width.
  final int capacity;

  /// Grid lines each way; 0 for none.
  final int gridLines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _GraphPainter(
        values: values,
        capacity: capacity,
        gridLines: gridLines,
        line: scheme.primary,
        fill: scheme.primary.withValues(alpha: 0.25),
        grid: scheme.outlineVariant.withValues(alpha: 0.5),
        border: scheme.outline,
      ),
      size: Size.infinite,
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.values,
    required this.capacity,
    required this.gridLines,
    required this.line,
    required this.fill,
    required this.grid,
    required this.border,
  });

  final List<double?> values;
  final int capacity;
  final int gridLines;
  final Color line;
  final Color fill;
  final Color grid;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    canvas.save();
    canvas.clipRect(frame);

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 1; i < gridLines; i++) {
      final x = size.width * i / gridLines;
      final y = size.height * i / gridLines;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final fillPaint = Paint()..color = fill;
    final linePaint = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round;

    // The newest value sits on the right edge; older ones step left.
    final step = capacity > 1 ? size.width / (capacity - 1) : size.width;
    final shown = values.length > capacity
        ? values.sublist(values.length - capacity)
        : values;
    Path? path;
    double? startX, endX;
    void finish() {
      final open = path;
      if (open == null) return;
      canvas.drawPath(
        Path.from(open)
          ..lineTo(endX!, size.height)
          ..lineTo(startX!, size.height)
          ..close(),
        fillPaint,
      );
      canvas.drawPath(open, linePaint);
      path = null;
    }

    for (final (index, value) in shown.indexed) {
      if (value == null) {
        finish();
        continue;
      }
      final x = size.width - (shown.length - 1 - index) * step;
      final y = size.height * (1 - value.clamp(0, 100) / 100);
      if (path == null) {
        path = Path()..moveTo(x, y);
        startX = x;
      } else {
        path!.lineTo(x, y);
      }
      endX = x;
    }
    finish();
    canvas.restore();

    canvas.drawRect(
      frame.deflate(0.5),
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_GraphPainter old) => true;
}

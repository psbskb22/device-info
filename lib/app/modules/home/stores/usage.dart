import 'package:flutter/foundation.dart' show immutable;

/// One process as the native side reports it: counters since it started.
@immutable
class ProcessSample {
  const ProcessSample({
    required this.pid,
    required this.name,
    required this.cpuMs,
    required this.memoryBytes,
  });

  final int pid;
  final String name;

  /// CPU time used since the process started, in milliseconds.
  final int cpuMs;
  final int memoryBytes;
}

/// How full one disk is.
@immutable
class VolumeUsage {
  const VolumeUsage({
    this.name,
    required this.totalBytes,
    required this.freeBytes,
  });

  /// Such as "C:"; `null` where there is one storage to show.
  final String? name;
  final int totalBytes;
  final int freeBytes;

  int get usedBytes => totalBytes - freeBytes;

  /// 0–100.
  double get percent => totalBytes <= 0 ? 0 : usedBytes * 100 / totalBytes;
}

/// The extra figures a platform may send with a usage sample, by their key
/// in the channel map. They are whole numbers. Only Windows sends them so
/// far.
abstract final class UsageStat {
  static const memoryCommittedBytes = 'memoryCommittedBytes';
  static const memoryCommitLimitBytes = 'memoryCommitLimitBytes';
  static const memoryCachedBytes = 'memoryCachedBytes';
  static const memoryPagedPoolBytes = 'memoryPagedPoolBytes';
  static const memoryNonPagedPoolBytes = 'memoryNonPagedPoolBytes';
  static const processCount = 'processCount';
  static const threadCount = 'threadCount';
  static const handleCount = 'handleCount';
  static const uptimeSeconds = 'uptimeSeconds';

  /// The processor's rated speed.
  static const cpuBaseMhz = 'cpuBaseMhz';

  static const all = [
    memoryCommittedBytes,
    memoryCommitLimitBytes,
    memoryCachedBytes,
    memoryPagedPoolBytes,
    memoryNonPagedPoolBytes,
    processCount,
    threadCount,
    handleCount,
    uptimeSeconds,
    cpuBaseMhz,
  ];
}

/// What the native side sends for `getUsage` on the usage channel. The CPU
/// figures are counters; [UsageReading.from] turns two samples into loads.
@immutable
class UsageSample {
  const UsageSample({
    this.cpuBusy,
    this.cpuTotal,
    this.cpuFrequencyMhz,
    this.gpuPercent,
    this.memoryTotalBytes,
    this.memoryAvailableBytes,
    this.volumes = const [],
    this.processes = const [],
    this.allProcesses = false,
    this.cpuName,
    this.stats = const {},
  });

  /// Reads the map the native side sends. Every key is optional:
  ///
  /// - `cpuBusy`, `cpuTotal`: time all cores spent working and in total since
  ///   boot, in any one unit.
  /// - `cpuFrequencyMhz`: the cores' average clock speed right now.
  /// - `gpuPercent`: 0–100.
  /// - `memoryTotalBytes`, `memoryAvailableBytes`.
  /// - `volumes`: maps of `name` (optional), `totalBytes` and `freeBytes`.
  /// - `processes`: maps of `pid`, `name`, `cpuMs` and `memoryBytes`.
  /// - `allProcesses`: `true` when `processes` covers the whole system, not
  ///   only this app.
  /// - `cpuName`: the processor's model.
  /// - any of the [UsageStat] keys.
  static UsageSample fromChannel(Map<String, Object?> info) {
    final volumes = <VolumeUsage>[];
    for (final volume in _maps(info['volumes'])) {
      final total = volume['totalBytes'] as int?;
      final free = volume['freeBytes'] as int?;
      if (total == null || free == null || total <= 0) continue;
      volumes.add(
        VolumeUsage(
          name: volume['name'] as String?,
          totalBytes: total,
          freeBytes: free.clamp(0, total),
        ),
      );
    }
    final processes = <ProcessSample>[];
    for (final process in _maps(info['processes'])) {
      final pid = process['pid'] as int?;
      final name = process['name'] as String?;
      if (pid == null || name == null || name.isEmpty) continue;
      processes.add(
        ProcessSample(
          pid: pid,
          name: name,
          cpuMs: process['cpuMs'] as int? ?? 0,
          memoryBytes: process['memoryBytes'] as int? ?? 0,
        ),
      );
    }
    return UsageSample(
      cpuBusy: info['cpuBusy'] as int?,
      cpuTotal: info['cpuTotal'] as int?,
      cpuFrequencyMhz: info['cpuFrequencyMhz'] as int?,
      gpuPercent: (info['gpuPercent'] as num?)?.toDouble().clamp(0, 100),
      memoryTotalBytes: info['memoryTotalBytes'] as int?,
      memoryAvailableBytes: info['memoryAvailableBytes'] as int?,
      volumes: volumes,
      processes: processes,
      allProcesses: info['allProcesses'] == true,
      cpuName: info['cpuName'] as String?,
      stats: {
        for (final key in UsageStat.all)
          if (info[key] case final int value) key: value,
      },
    );
  }

  static Iterable<Map<Object?, Object?>> _maps(Object? list) =>
      list is List ? list.whereType<Map<Object?, Object?>>() : const [];

  final int? cpuBusy;
  final int? cpuTotal;
  final int? cpuFrequencyMhz;
  final double? gpuPercent;
  final int? memoryTotalBytes;
  final int? memoryAvailableBytes;
  final List<VolumeUsage> volumes;
  final List<ProcessSample> processes;
  final bool allProcesses;
  final String? cpuName;

  /// By [UsageStat] key.
  final Map<String, int> stats;
}

/// How much memory is in use.
@immutable
class MemoryUsage {
  const MemoryUsage({required this.totalBytes, required this.availableBytes});

  final int totalBytes;
  final int availableBytes;

  int get usedBytes => totalBytes - availableBytes;

  /// 0–100.
  double get percent => totalBytes <= 0 ? 0 : usedBytes * 100 / totalBytes;
}

/// What one app is using: its processes, added up.
@immutable
class AppUsage {
  const AppUsage({
    required this.name,
    required this.cpuPercent,
    required this.memoryBytes,
    this.processCount = 1,
  });

  final String name;

  /// Share of all cores, 0–100; `null` until there are two samples.
  final double? cpuPercent;
  final int memoryBytes;
  final int processCount;
}

/// The usage figures as the usage tab shows them.
@immutable
class UsageReading {
  const UsageReading({
    this.cpuPercent,
    this.cpuReported = false,
    this.cores,
    this.cpuFrequencyMhz,
    this.gpuPercent,
    this.memory,
    this.volumes = const [],
    this.apps = const [],
    this.allApps = false,
    this.cpuName,
    this.stats = const {},
  });

  /// Works the loads out from [current] and the sample taken [elapsed]
  /// before it. Without a [previous] sample the CPU loads are `null`.
  factory UsageReading.from(
    UsageSample current, {
    UsageSample? previous,
    Duration elapsed = Duration.zero,
    int? cores,
  }) {
    final total = current.memoryTotalBytes;
    final available = current.memoryAvailableBytes;
    return UsageReading(
      cpuPercent: _cpuPercent(current, previous),
      cpuReported: current.cpuBusy != null && current.cpuTotal != null,
      cores: cores,
      cpuFrequencyMhz: current.cpuFrequencyMhz,
      gpuPercent: current.gpuPercent,
      memory: total == null || available == null || total <= 0
          ? null
          : MemoryUsage(
              totalBytes: total,
              availableBytes: available.clamp(0, total),
            ),
      volumes: current.volumes,
      apps: _apps(current, previous, elapsed, cores ?? 1),
      allApps: current.allProcesses,
      cpuName: current.cpuName,
      stats: current.stats,
    );
  }

  static double? _cpuPercent(UsageSample current, UsageSample? previous) {
    final busy = current.cpuBusy, total = current.cpuTotal;
    final busyBefore = previous?.cpuBusy, totalBefore = previous?.cpuTotal;
    if (busy == null ||
        total == null ||
        busyBefore == null ||
        totalBefore == null) {
      return null;
    }
    final span = total - totalBefore;
    // No time has passed, or a counter started over.
    if (span <= 0 || busy < busyBefore) return null;
    return ((busy - busyBefore) * 100 / span).clamp(0, 100);
  }

  /// One entry per app name, busiest first.
  static List<AppUsage> _apps(
    UsageSample current,
    UsageSample? previous,
    Duration elapsed,
    int cores,
  ) {
    final before = {
      for (final process in previous?.processes ?? const <ProcessSample>[])
        process.pid: process,
    };
    final capacityMs = elapsed.inMicroseconds / 1000 * cores;

    final cpuMs = <String, double>{};
    final memory = <String, int>{};
    final count = <String, int>{};
    for (final process in current.processes) {
      final name = process.name;
      memory[name] = (memory[name] ?? 0) + process.memoryBytes;
      count[name] = (count[name] ?? 0) + 1;
      final earlier = before[process.pid];
      // A new process, or one that took over an old one's id, counts from 0.
      final used =
          earlier == null ||
              earlier.name != name ||
              earlier.cpuMs > process.cpuMs
          ? 0
          : process.cpuMs - earlier.cpuMs;
      cpuMs[name] = (cpuMs[name] ?? 0) + used;
    }

    final measured = previous != null && capacityMs > 0;
    final apps = [
      for (final name in memory.keys)
        AppUsage(
          name: name,
          cpuPercent: measured
              ? (cpuMs[name]! * 100 / capacityMs).clamp(0, 100)
              : null,
          memoryBytes: memory[name]!,
          processCount: count[name]!,
        ),
    ];
    apps.sort((a, b) {
      final byCpu = (b.cpuPercent ?? 0).compareTo(a.cpuPercent ?? 0);
      return byCpu != 0 ? byCpu : b.memoryBytes.compareTo(a.memoryBytes);
    });
    return apps;
  }

  /// Load across all cores, 0–100. `null` until there are two samples, and
  /// where the system keeps it from apps (see [cpuReported]).
  final double? cpuPercent;

  /// Whether the system shares its CPU load at all. Android does not.
  final bool cpuReported;
  final int? cores;
  final int? cpuFrequencyMhz;

  /// 0–100, or `null` where the system does not report it.
  final double? gpuPercent;
  final MemoryUsage? memory;
  final List<VolumeUsage> volumes;

  /// Busiest first.
  final List<AppUsage> apps;

  /// `true` when [apps] covers the whole system; otherwise it is this app.
  final bool allApps;

  /// The processor's model, where the platform says.
  final String? cpuName;

  /// Extra figures by [UsageStat] key; empty where the platform sends none.
  final Map<String, int> stats;

  /// Nothing to show, as in a browser.
  bool get isEmpty =>
      !cpuReported &&
      cpuFrequencyMhz == null &&
      gpuPercent == null &&
      memory == null &&
      volumes.isEmpty &&
      apps.isEmpty;
}

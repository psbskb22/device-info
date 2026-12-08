import 'dart:async';

import 'package:just_signals/just_signals.dart';

import 'polling_store.dart';
import 'usage.dart';
import 'usage_reader.dart';

export 'usage.dart';

/// Reads the usage counters once; `null` when the read gave nothing.
typedef UsageSampler = Future<UsageSample?> Function();

/// Turns each sample into a [UsageReading] by comparing it with the one
/// before, and keeps the last [capacity] readings.
class _UsageMeter {
  _UsageMeter(this._sample, this._cores, this.capacity);

  final int capacity;
  final List<UsageReading> history = [];

  final UsageSampler _sample;
  final int? _cores;
  final Stopwatch _sincePrevious = Stopwatch();
  UsageSample? _previous;

  Future<UsageReading?> read() async {
    final sample = await _sample();
    if (sample == null) return null;
    final reading = UsageReading.from(
      sample,
      previous: _previous,
      elapsed: _sincePrevious.elapsed,
      cores: _cores,
    );
    _previous = sample;
    history.add(reading);
    if (history.length > capacity) history.removeAt(0);
    _sincePrevious
      ..reset()
      ..start();
    return reading;
  }
}

/// Polls CPU, GPU, memory, storage and app usage while the usage tab is
/// open, and publishes each reading on [reading].
///
/// Loads need two samples, so the first reading has none; [start] takes a
/// second one soon after instead of waiting a whole [interval].
class UsageStore extends PollingStore<UsageReading> {
  UsageStore({
    UsageSampler? sample,
    int? cores,
    Duration interval = const Duration(seconds: 2),
    Duration warmUp = const Duration(milliseconds: 700),
    int historyLength = 60,
  }) : this._(
         _UsageMeter(
           sample ?? readUsageSample,
           cores ?? processorCount,
           historyLength,
         ),
         interval,
         warmUp,
       );

  UsageStore._(this._meter, Duration interval, this.warmUp)
    : super(read: _meter.read, interval: interval, name: 'usage');

  final _UsageMeter _meter;

  /// The latest readings, oldest first, for the performance graphs: at most
  /// [historyLength], one per [interval]. It starts over after a [stop], so
  /// the graphs never bridge a gap.
  List<UsageReading> get history => List.unmodifiable(_meter.history);

  int get historyLength => _meter.capacity;

  /// How much time a full [history] covers.
  Duration get historySpan => interval * historyLength;

  /// How long after [start] the second sample is taken.
  final Duration warmUp;

  Timer? _warmUpTimer;

  /// How many widgets are showing the usage right now.
  int _watchers = 0;

  Signal<UsageReading?> get reading => value;

  /// Polls for as long as at least one widget is watching. Pair each call
  /// with [unwatch]. When the layout changes, the new usage widget arrives
  /// before the old one leaves, and the polling carries on through that.
  void watch() {
    if (_watchers++ == 0) start();
  }

  void unwatch() {
    if (_watchers > 0 && --_watchers == 0) stop();
  }

  @override
  void start() {
    if (isRunning) return;
    super.start();
    if (!isRunning) return;
    _warmUpTimer = Timer(warmUp, refresh);
  }

  @override
  void stop() {
    _warmUpTimer?.cancel();
    _warmUpTimer = null;
    super.stop();
    _meter.history.clear();
  }
}

import 'dart:async';

import 'package:just_signals/just_signals.dart';

import 'polling_store.dart';
import 'usage.dart';
import 'usage_reader.dart';

export 'usage.dart';

/// Reads the usage counters once; `null` when the read gave nothing.
typedef UsageSampler = Future<UsageSample?> Function();

/// Turns each sample into a [UsageReading] by comparing it with the one
/// before.
class _UsageMeter {
  _UsageMeter(this._sample, this._cores);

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
    super.interval = const Duration(seconds: 2),
    this.warmUp = const Duration(milliseconds: 700),
  }) : super(
         read: _UsageMeter(
           sample ?? readUsageSample,
           cores ?? processorCount,
         ).read,
         name: 'usage',
       );

  /// How long after [start] the second sample is taken.
  final Duration warmUp;

  Timer? _warmUpTimer;

  Signal<UsageReading?> get reading => value;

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
  }
}

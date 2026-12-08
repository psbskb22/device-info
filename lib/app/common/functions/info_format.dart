import 'essential_functions/essentail_functions.dart';

/// Shown for values the platform does not report.
const notAvailable = 'Not available';

/// How an info row shows [value]: missing values as [notAvailable], booleans
/// as Yes or No, enums by name, and lists joined by commas.
String formatInfoValue(Object? value) => switch (value) {
  null => notAvailable,
  String text when text.trim().isEmpty => notAvailable,
  bool flag => flag ? 'Yes' : 'No',
  Enum item =>
    item.name
        .replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]}')
        .toCapitalized(),
  Iterable<Object?> items when items.isEmpty => notAvailable,
  Iterable<Object?> items => items.map(formatInfoValue).join(', '),
  _ => '$value',
};

/// [gigabytes] as "32 GB", or "7.5 GB" when not a whole number.
String formatGigabytes(num gigabytes) => gigabytes == gigabytes.roundToDouble()
    ? '${gigabytes.round()} GB'
    : '${gigabytes.toStringAsFixed(1)} GB';

/// [bytes] in the largest unit that fits, such as "512 MB" or "7.5 GB"
/// (1 GB = 1024 MB).
String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final text = value >= 100 || unit == 0
      ? value.round().toString()
      : value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
  return '$text ${units[unit]}';
}

/// [percent] (0–100) as "42%"; below 10, to one decimal, as "4.2%".
String formatPercent(double percent) => percent >= 10 || percent == 0
    ? '${percent.round()}%'
    : '${percent.toStringAsFixed(1)}%';

/// [time] as "2 h 14 min", "14 min" or, under a minute, "< 1 min".
String formatDuration(Duration time) {
  final hours = time.inHours;
  final minutes = time.inMinutes.remainder(60);
  if (hours > 0) return minutes == 0 ? '$hours h' : '$hours h $minutes min';
  return minutes == 0 ? '< 1 min' : '$minutes min';
}

/// [seconds] since the system started as days:hours:minutes:seconds, such
/// as "0:07:43:52", the way a task manager shows it.
String formatUptime(int seconds) {
  String two(int value) => value.toString().padLeft(2, '0');
  final time = Duration(seconds: seconds);
  return '${time.inDays}:${two(time.inHours.remainder(24))}:'
      '${two(time.inMinutes.remainder(60))}:'
      '${two(time.inSeconds.remainder(60))}';
}

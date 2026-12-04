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

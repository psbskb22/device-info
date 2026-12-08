import 'package:device_info/app/common/functions/info_format.dart';
import 'package:material_ui/material_ui.dart';

/// A card of label / value rows, and a titled card for each of [sections]
/// that has rows. Shows a spinner while there are no rows at all.
///
/// Keys are the labels as shown; values go through [formatInfoValue], so
/// missing ones read "Not available". The text can be selected and copied.
class InfoWidget extends StatelessWidget {
  final Map<String, Object?> map;

  /// Scrolls with the list, above the card.
  final Widget? header;

  /// Above the card of [map], when there are [sections] to tell it from.
  final String? title;

  /// More cards below, by title. Empty ones are left out, so each can load
  /// on its own.
  final Map<String, Map<String, Object?>> sections;

  const InfoWidget({
    super.key,
    required this.map,
    this.header,
    this.title,
    this.sections = const {},
  });

  @override
  Widget build(BuildContext context) {
    final cards = [
      if (map.isNotEmpty) (title, map),
      for (final MapEntry(:key, :value) in sections.entries)
        if (value.isNotEmpty) (key, value),
    ];
    if (cards.isEmpty) return const Center(child: CircularProgressIndicator());
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    return SelectionArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (header case final header?)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: header),
          for (final (position, (title, rows)) in cards.indexed) ...[
            if (position > 0) const SizedBox(height: 20),
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(title, style: titleStyle),
              ),
            Card(
              child: Column(
                // Full-width rows, so short ones start at the left edge too.
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, MapEntry(:key, :value))
                      in rows.entries.indexed) ...[
                    if (index > 0) const Divider(indent: 20, endIndent: 20),
                    InfoRow(label: key, value: formatInfoValue(value)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One label and its value: side by side when there is room, else stacked.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  /// From this width the label sits to the left of the value.
  static const sideBySideWidth = 520.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelText = Text(
      label,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final valueText = Text(value, style: theme.textTheme.bodyLarge);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= sideBySideWidth
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 200, child: labelText),
                  const SizedBox(width: 16),
                  Expanded(child: valueText),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [labelText, const SizedBox(height: 2), valueText],
              ),
      ),
    );
  }
}

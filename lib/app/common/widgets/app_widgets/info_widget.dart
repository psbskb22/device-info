import 'package:device_info/app/common/functions/info_format.dart';
import 'package:material_ui/material_ui.dart';

/// A card of label / value rows. Shows a spinner while [map] is empty.
///
/// Keys are the labels as shown; values go through [formatInfoValue], so
/// missing ones read "Not available". The text can be selected and copied.
class InfoWidget extends StatelessWidget {
  final Map<String, Object?> map;

  /// Scrolls with the list, above the card.
  final Widget? header;

  const InfoWidget({super.key, required this.map, this.header});

  @override
  Widget build(BuildContext context) {
    if (map.isEmpty) return const Center(child: CircularProgressIndicator());
    return SelectionArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (header case final header?)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: header),
          Card(
            child: Column(
              // Full-width rows, so short ones start at the left edge too.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, MapEntry(:key, :value))
                    in map.entries.indexed) ...[
                  if (index > 0) const Divider(indent: 20, endIndent: 20),
                  InfoRow(label: key, value: formatInfoValue(value)),
                ],
              ],
            ),
          ),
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

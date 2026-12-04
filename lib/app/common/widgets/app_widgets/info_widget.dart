import 'package:device_info/app/common/functions/info_format.dart';
import 'package:material_ui/material_ui.dart';

/// A list of `label: value` cards. Shows a spinner while [map] is empty.
///
/// Keys are the labels as shown; values go through [formatInfoValue], so
/// missing ones read "Not available".
class InfoWidget extends StatelessWidget {
  final Map<String, Object?> map;

  /// Scrolls with the list, above the first row.
  final Widget? header;

  const InfoWidget({super.key, required this.map, this.header});

  @override
  Widget build(BuildContext context) => map.isEmpty
      ? const Center(child: CircularProgressIndicator())
      : Column(
          children: [
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.0,
                  vertical: 5.0,
                ),
                children: [
                  ?header,
                  for (final MapEntry(:key, :value) in map.entries)
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor
                            .withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 30,
                      ),
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '$key:',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              formatInfoValue(value),
                              maxLines: 10,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 17),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
}

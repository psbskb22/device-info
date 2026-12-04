import 'package:material_ui/material_ui.dart';

/// A list of `key: value` cards. Shows a spinner while [map] is empty, and
/// skips entries whose key or value is an empty string (used as spacers).
class InfoWidget extends StatelessWidget {
  final Map<String, dynamic> map;

  const InfoWidget({super.key, required this.map});

  @override
  Widget build(BuildContext context) => map.isEmpty
      ? const Center(child: CircularProgressIndicator())
      : Column(
          children: [
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
                children: [
                  for (final MapEntry(:key, :value) in map.entries)
                    if (key != '' && value != '')
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .primaryColor
                              .withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 30),
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '$key:',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 17),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '$value',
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

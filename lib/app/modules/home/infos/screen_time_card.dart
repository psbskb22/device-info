import 'package:device_info/api/screen_time_api.dart';
import 'package:device_info/app/common/functions/info_format.dart';
import 'package:material_ui/material_ui.dart';

/// Today's screen time per app on Android, or, until usage access is on, why
/// it is missing and the button that opens the setting. Nothing on other
/// platforms.
class ScreenTimeCard extends StatelessWidget {
  const ScreenTimeCard({
    super.key,
    required this.access,
    required this.apps,
    required this.onAllow,
    this.limit = 8,
  });

  final ScreenTimeAccess access;

  /// Longest first.
  final List<AppScreenTime> apps;

  /// Opens Android's usage access settings.
  final VoidCallback onAllow;

  /// How many apps to list.
  final int limit;

  @override
  Widget build(BuildContext context) {
    return switch (access) {
      ScreenTimeAccess.notSupported => const SizedBox.shrink(),
      ScreenTimeAccess.denied => _AskCard(onAllow: onAllow),
      ScreenTimeAccess.granted => _TimesCard(apps: apps, limit: limit),
    };
  }
}

class _AskCard extends StatelessWidget {
  const _AskCard({required this.onAllow});

  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.hourglass_top_rounded,
                  color: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'See screen time per app',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Android only shares how long each app was used with apps '
              'that have usage access. Turn it on for Device Info in the '
              'next screen; the figures stay on this device.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAllow,
              child: const Text('Allow usage access'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimesCard extends StatelessWidget {
  const _TimesCard({required this.apps, required this.limit});

  final List<AppScreenTime> apps;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final shown = apps.take(limit).toList();
    final total = apps.fold(Duration.zero, (sum, app) => sum + app.time);
    final longest = shown.isEmpty ? Duration.zero : shown.first.time;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(
                    Icons.hourglass_top_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Screen time today',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (apps.isNotEmpty)
                    Text(
                      formatDuration(total),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                apps.isEmpty
                    ? 'No app use recorded since midnight.'
                    : apps.length == 1
                    ? '1 app used since midnight'
                    : 'The ${shown.length} most used of ${apps.length} apps '
                          'since midnight',
                style: muted,
              ),
            ),
            for (final app in shown) ...[
              const Divider(indent: 20, endIndent: 20),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            app.name,
                            style: theme.textTheme.bodyLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          formatDuration(app.time),
                          style: theme.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Each bar is relative to the most used app.
                    LinearProgressIndicator(
                      value: longest.inMilliseconds == 0
                          ? 0
                          : app.time.inMilliseconds / longest.inMilliseconds,
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(2),
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

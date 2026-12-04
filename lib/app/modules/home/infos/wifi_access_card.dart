import 'package:device_info/api/wifi_access.dart';
import 'package:material_ui/material_ui.dart';

/// Explains why the Wi-Fi name and BSSID are missing on Android and offers
/// the one step that brings them back. Nothing when there is nothing to do.
class WifiAccessCard extends StatelessWidget {
  const WifiAccessCard({
    super.key,
    required this.access,
    required this.onAction,
    this.busy = false,
  });

  final WifiAccess access;

  /// Asks for access, or opens the settings page that [access] calls for.
  final VoidCallback onAction;

  /// While the permission dialog is open.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final (message, action) = switch (access) {
      WifiAccess.denied => (
        'Android only shares the Wi-Fi name and BSSID with apps that have '
            'location access. Device Info uses it for nothing else and '
            'never reads your location.',
        'Allow location access',
      ),
      WifiAccess.approximate => (
        'Android only shares the Wi-Fi name and BSSID with precise '
            'location, and approximate location was chosen.',
        'Allow precise location',
      ),
      WifiAccess.permanentlyDenied => (
        'Location access is off for Device Info. Turn it on, with precise '
            'location, in the app settings to see the Wi-Fi name and BSSID.',
        'Open app settings',
      ),
      WifiAccess.locationOff => (
        'Location is turned off, so Android hides the Wi-Fi name and BSSID.',
        'Turn on location',
      ),
      WifiAccess.granted || WifiAccess.notNeeded => (null, null),
    };
    if (message == null || action == null) return const SizedBox.shrink();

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
                  Icons.wifi_lock_rounded,
                  color: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Wi-Fi name hidden',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : onAction,
              child: Text(action),
            ),
          ],
        ),
      ),
    );
  }
}

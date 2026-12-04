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

    final primary = Theme.of(context).primaryColor;
    return Container(
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.wifi_lock),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Wi-Fi name hidden',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
            ),
            onPressed: busy ? null : onAction,
            child: Text(action),
          ),
        ],
      ),
    );
  }
}

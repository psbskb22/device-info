import 'package:flutter/foundation.dart' show immutable, setEquals;

/// A kind of network the device is using.
enum ConnectionType {
  wifi('Wi-Fi'),
  mobile('Mobile data'),
  ethernet('Ethernet'),
  vpn('VPN'),
  bluetooth('Bluetooth'),
  other('Other');

  const ConnectionType(this.label);

  final String label;
}

/// How the device is connected right now.
@immutable
class Connection {
  const Connection({required this.online, this.types = const {}});

  const Connection.offline() : this(online: false);

  /// Reads the list the native side sends for `getConnection` on the
  /// connection channel: the [ConnectionType] names in use, such as
  /// `["wifi", "vpn"]`, or an empty list when offline.
  static Connection fromChannel(List<Object?> names) {
    if (names.isEmpty) return const Connection.offline();
    final byName = ConnectionType.values.asNameMap();
    final types = {
      for (final name in names) byName[name] ?? ConnectionType.other,
    };
    return Connection(online: true, types: types);
  }

  /// Reads `navigator.connection.type` from the browser's Network
  /// Information API, for a browser that is online. Most desktop browsers
  /// leave it out, so `null` means "online, type unknown".
  static Connection fromWebType(String? type) => switch (type) {
        'none' => const Connection.offline(),
        'wifi' => const Connection(online: true, types: {ConnectionType.wifi}),
        'cellular' =>
          const Connection(online: true, types: {ConnectionType.mobile}),
        'ethernet' =>
          const Connection(online: true, types: {ConnectionType.ethernet}),
        'bluetooth' =>
          const Connection(online: true, types: {ConnectionType.bluetooth}),
        'wimax' || 'mixed' || 'other' =>
          const Connection(online: true, types: {ConnectionType.other}),
        _ => const Connection(online: true),
      };

  final bool online;

  /// Empty when offline, or when the platform does not say.
  final Set<ConnectionType> types;

  /// Such as "Wi-Fi + VPN", "Online" or "Offline".
  String get label {
    if (!online) return 'Offline';
    if (types.isEmpty) return 'Online';
    return ConnectionType.values
        .where(types.contains)
        .map((type) => type.label)
        .join(' + ');
  }

  @override
  bool operator ==(Object other) =>
      other is Connection &&
      other.online == online &&
      setEquals(other.types, types);

  @override
  int get hashCode => Object.hash(online, Object.hashAllUnordered(types));

  @override
  String toString() => 'Connection($label)';
}

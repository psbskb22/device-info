import 'package:just_signals/just_signals.dart';

import 'connection.dart';
import 'connection_reader.dart';
import 'polling_store.dart';

export 'connection.dart';

/// Reads the connection once; `null` where the platform cannot tell.
typedef ConnectionReader = Future<Connection?> Function();

/// Checks the connection every few seconds and publishes it on [connection],
/// which only notifies when it changes.
class ConnectionStore extends PollingStore<Connection> {
  ConnectionStore({
    ConnectionReader? read,
    super.interval = const Duration(seconds: 3),
  }) : super(read: read ?? readConnection, name: 'connection');

  Signal<Connection?> get connection => value;
}

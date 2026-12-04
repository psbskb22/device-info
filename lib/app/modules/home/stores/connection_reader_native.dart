import 'package:flutter/services.dart';

import 'connection.dart';

/// Answered by the app's own code on each platform: MainActivity (Android),
/// AppDelegate (iOS), MainFlutterWindow (macOS), connection_reader.cpp
/// (Windows) and my_application.cc (Linux).
const connectionChannel = MethodChannel('com.psbskb.deviceinfo/connection');

/// How the device is connected, or `null` where the platform cannot tell.
Future<Connection?> readConnection() async {
  try {
    final names =
        await connectionChannel.invokeListMethod<Object?>('getConnection');
    return names == null ? null : Connection.fromChannel(names);
  } on MissingPluginException {
    return null;
  }
}

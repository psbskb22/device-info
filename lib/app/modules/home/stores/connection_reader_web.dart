import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'connection.dart';

@JS('navigator')
external JSObject get _navigator;

/// How the browser is connected: offline per `navigator.onLine`, otherwise
/// the type from the Network Information API where the browser has it
/// (Chromium on Android), or just "online".
Future<Connection?> readConnection() async {
  final online = (_navigator['onLine'] as JSBoolean?)?.toDart ?? true;
  if (!online) return const Connection.offline();

  final info = _navigator['connection'] as JSObject?;
  final type = (info?['type'] as JSString?)?.toDart;
  return Connection.fromWebType(type);
}

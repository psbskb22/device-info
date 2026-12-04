import 'package:device_info/app/modules/home/stores/connection_reader_native.dart';
import 'package:device_info/app/modules/home/stores/connection_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('Connection.fromChannel', () {
    test('an empty list means offline', () {
      final connection = Connection.fromChannel(const []);
      expect(connection.online, isFalse);
      expect(connection.label, 'Offline');
    });

    test('names the networks in a fixed order', () {
      expect(Connection.fromChannel(const ['wifi']).label, 'Wi-Fi');
      expect(Connection.fromChannel(const ['vpn', 'wifi']).label, 'Wi-Fi + VPN');
      expect(Connection.fromChannel(const ['mobile']).label, 'Mobile data');
    });

    test('reads names it does not know as other', () {
      expect(Connection.fromChannel(const ['satellite']).label, 'Other');
    });

    test('compares by value, whatever the order', () {
      expect(
        Connection.fromChannel(const ['wifi', 'vpn']),
        Connection.fromChannel(const ['vpn', 'wifi']),
      );
      expect(
        Connection.fromChannel(const ['wifi']),
        isNot(Connection.fromChannel(const ['ethernet'])),
      );
    });
  });

  group('Connection.fromWebType', () {
    test('maps the Network Information API types', () {
      expect(Connection.fromWebType('wifi').label, 'Wi-Fi');
      expect(Connection.fromWebType('cellular').label, 'Mobile data');
      expect(Connection.fromWebType('none').label, 'Offline');
    });

    test('says only "Online" when the browser does not tell', () {
      expect(Connection.fromWebType(null).label, 'Online');
      expect(Connection.fromWebType('unknown').label, 'Online');
    });
  });

  group('readConnection (native)', () {
    void answer(Object? reply) {
      messenger.setMockMethodCallHandler(connectionChannel, (call) async {
        expect(call.method, 'getConnection');
        return reply;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(connectionChannel, null),
      );
    }

    test('reads the types the platform sends', () async {
      answer(['ethernet']);
      expect((await readConnection())?.label, 'Ethernet');
      answer(<String>[]);
      expect((await readConnection())?.label, 'Offline');
    });

    test('gives null without an answer or a handler', () async {
      answer(null);
      expect(await readConnection(), isNull);
      messenger.setMockMethodCallHandler(connectionChannel, null);
      expect(await readConnection(), isNull);
    });
  });

  test('ConnectionStore only notifies when the connection changes', () async {
    var next = Connection.fromChannel(const ['wifi']);
    final store = ConnectionStore(read: () async => next);
    addTearDown(store.dispose);
    var notified = 0;
    store.connection.addListener(() => notified++);

    await store.refresh();
    await store.refresh();
    expect(store.connection.value?.label, 'Wi-Fi');
    expect(notified, 1);

    next = const Connection.offline();
    await store.refresh();
    expect(store.connection.value?.label, 'Offline');
    expect(notified, 2);
  });
}

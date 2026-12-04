import 'package:device_info/api/wifi_access.dart';
import 'package:device_info/app/modules/home/infos/wifi_access_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Answers the channel with [reply], or throws it if it is an exception,
  /// and records the methods called.
  List<String> answer(Object? reply) {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(WifiAccessApi.channel, (call) async {
      calls.add(call.method);
      if (reply is Exception) throw reply;
      return reply;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(WifiAccessApi.channel, null),
    );
    return calls;
  }

  void runAs(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  group('WifiAccessApi on Android', () {
    setUp(() => runAs(TargetPlatform.android));

    test('reads the status the activity sends', () async {
      final calls = answer('locationOff');
      expect(await WifiAccessApi.status(), WifiAccess.locationOff);
      expect(calls, ['status']);
    });

    test('returns what the permission dialog decided', () async {
      final calls = answer('permanentlyDenied');
      expect(await WifiAccessApi.request(), WifiAccess.permanentlyDenied);
      expect(calls, ['request']);
    });

    test('treats unknown answers and errors as denied', () async {
      answer('somethingNew');
      expect(await WifiAccessApi.status(), WifiAccess.denied);
      answer(PlatformException(code: 'BUSY'));
      expect(await WifiAccessApi.request(), WifiAccess.denied);
    });
  });

  test('WifiAccessApi asks nothing on other platforms', () async {
    runAs(TargetPlatform.iOS);
    final calls = answer('denied');
    expect(await WifiAccessApi.status(), WifiAccess.notNeeded);
    expect(calls, isEmpty);
  });

  group('WifiAccessCard', () {
    Future<List<int>> show(
      WidgetTester tester,
      WifiAccess access, {
      bool busy = false,
    }) async {
      final taps = <int>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: WifiAccessCard(
            access: access,
            busy: busy,
            onAction: () => taps.add(1),
          ),
        ),
      ));
      return taps;
    }

    for (final (access, button) in [
      (WifiAccess.denied, 'Allow location access'),
      (WifiAccess.approximate, 'Allow precise location'),
      (WifiAccess.permanentlyDenied, 'Open app settings'),
      (WifiAccess.locationOff, 'Turn on location'),
    ]) {
      testWidgets('offers "$button" when ${access.name}', (tester) async {
        final taps = await show(tester, access);
        expect(find.text('Wi-Fi name hidden'), findsOneWidget);
        await tester.tap(find.text(button));
        expect(taps, [1]);
      });
    }

    testWidgets('shows nothing when the Wi-Fi name can be read', (
      tester,
    ) async {
      await show(tester, WifiAccess.granted);
      expect(find.text('Wi-Fi name hidden'), findsNothing);
      await show(tester, WifiAccess.notNeeded);
      expect(find.text('Wi-Fi name hidden'), findsNothing);
    });

    testWidgets('disables the button while the dialog is open', (
      tester,
    ) async {
      final taps = await show(tester, WifiAccess.denied, busy: true);
      await tester.tap(find.text('Allow location access'));
      expect(taps, isEmpty);
    });
  });
}

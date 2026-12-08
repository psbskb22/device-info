import 'package:device_info/api/screen_time_api.dart';
import 'package:device_info/app/common/functions/info_format.dart';
import 'package:device_info/app/modules/home/infos/screen_time_card.dart';
import 'package:device_info/app/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Answers each method with its entry in [replies], throwing it if it is
  /// an exception, and records the methods called.
  List<String> answer(Map<String, Object?> replies) {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(ScreenTimeApi.channel, (call) async {
      calls.add(call.method);
      final reply = replies[call.method];
      if (reply is Exception) throw reply;
      return reply;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(ScreenTimeApi.channel, null),
    );
    return calls;
  }

  void runAs(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  group('ScreenTimeApi on Android', () {
    setUp(() => runAs(TargetPlatform.android));

    test('reads whether usage access is on', () async {
      answer({'status': 'granted'});
      expect(await ScreenTimeApi.status(), ScreenTimeAccess.granted);
      answer({'status': 'denied'});
      expect(await ScreenTimeApi.status(), ScreenTimeAccess.denied);
      answer({'status': PlatformException(code: 'X')});
      expect(await ScreenTimeApi.status(), ScreenTimeAccess.denied);
    });

    test('reads the apps the activity sends, longest first', () async {
      final calls = answer({
        'getToday': [
          {'package': 'a.mail', 'name': 'Mail', 'foregroundMs': 60000},
          {'package': 'a.web', 'name': 'Browser', 'foregroundMs': 7200000},
          {'package': 'a.none', 'name': 'Unused', 'foregroundMs': 0},
          {'package': 'a.nameless', 'foregroundMs': 5000},
          'junk',
        ],
      });
      final apps = await ScreenTimeApi.today();
      expect(calls, ['getToday']);
      expect(apps.map((app) => app.name), ['Browser', 'Mail']);
      expect(apps.first.package, 'a.web');
      expect(apps.first.time, const Duration(hours: 2));
    });

    test('gives no apps when the read fails', () async {
      answer({'getToday': PlatformException(code: 'UNAVAILABLE')});
      expect(await ScreenTimeApi.today(), isEmpty);
    });

    test('opens the usage access settings', () async {
      final calls = answer({});
      await ScreenTimeApi.openSettings();
      expect(calls, ['openSettings']);
    });
  });

  test('ScreenTimeApi asks nothing on other platforms', () async {
    runAs(TargetPlatform.windows);
    final calls = answer({'status': 'granted'});
    expect(await ScreenTimeApi.status(), ScreenTimeAccess.notSupported);
    expect(await ScreenTimeApi.today(), isEmpty);
    expect(calls, isEmpty);
  });

  group('ScreenTimeCard', () {
    Future<void> pump(
      WidgetTester tester,
      ScreenTimeAccess access, {
      List<AppScreenTime> apps = const [],
      VoidCallback? onAllow,
    }) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ScreenTimeCard(
                access: access,
                apps: apps,
                onAllow: onAllow ?? () {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    testWidgets('shows nothing where there is no screen time', (tester) async {
      await pump(tester, ScreenTimeAccess.notSupported);
      expect(find.byType(Card), findsNothing);
    });

    testWidgets('asks for usage access until it is on', (tester) async {
      var asked = 0;
      await pump(tester, ScreenTimeAccess.denied, onAllow: () => asked++);
      expect(find.text('See screen time per app'), findsOneWidget);
      await tester.tap(find.text('Allow usage access'));
      expect(asked, 1);
    });

    testWidgets('lists the most used apps and the total', (tester) async {
      await pump(
        tester,
        ScreenTimeAccess.granted,
        apps: const [
          AppScreenTime(
            package: 'a.web',
            name: 'Browser',
            time: Duration(hours: 2, minutes: 5),
          ),
          AppScreenTime(
            package: 'a.mail',
            name: 'Mail',
            time: Duration(minutes: 25),
          ),
          AppScreenTime(
            package: 'a.cam',
            name: 'Camera',
            time: Duration(seconds: 20),
          ),
        ],
      );
      expect(find.text('Screen time today'), findsOneWidget);
      expect(find.text('2 h 30 min'), findsOneWidget); // the total
      expect(
        find.text('The 3 most used of 3 apps since midnight'),
        findsOneWidget,
      );
      expect(find.text('Browser'), findsOneWidget);
      expect(find.text('2 h 5 min'), findsOneWidget);
      expect(find.text('25 min'), findsOneWidget);
      expect(find.text('< 1 min'), findsOneWidget);
    });

    testWidgets('says when nothing was used yet', (tester) async {
      await pump(tester, ScreenTimeAccess.granted);
      expect(find.text('No app use recorded since midnight.'), findsOneWidget);
    });
  });

  test('formatDuration drops the parts that are zero', () {
    expect(formatDuration(Duration.zero), '< 1 min');
    expect(formatDuration(const Duration(seconds: 59)), '< 1 min');
    expect(formatDuration(const Duration(minutes: 14)), '14 min');
    expect(formatDuration(const Duration(hours: 2)), '2 h');
    expect(formatDuration(const Duration(hours: 2, minutes: 14)), '2 h 14 min');
  });
}

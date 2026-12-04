// Draws the app's icon and writes it for every platform:
//
//   flutter test tool/make_icons.dart
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'icons/icon_files.dart';

/// The app's green (its theme's seed colour in the middle), light to deep.
const _greens = [Color(0xFFC2F7B4), Color(0xFF8AE88E), Color(0xFF3DBB6C)];
const _deepGreen = Color(0xFF1E8A4C);
const _screen = Color(0xFFEAFBEA);
const _rows = Color(0xFFB5E3BC);

/// Where the phone and its parts are, for a square [size] across with the
/// phone [scale] of it tall.
final class _Phone {
  _Phone(double size, double scale) {
    final height = size * scale;
    final width = height * 0.58;
    body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size / 2, size / 2),
        width: width,
        height: height,
      ),
      Radius.circular(width * 0.2),
    );
    final inset = width * 0.075;
    screen = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        body.left + inset,
        body.top + inset,
        body.right - inset,
        body.bottom - inset,
      ),
      Radius.circular(width * 0.13),
    );
    island = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size / 2, screen.top + height * 0.05),
        width: width * 0.26,
        height: height * 0.038,
      ),
      Radius.circular(height),
    );
    badge = Offset(size / 2, screen.top + screen.height * 0.4);
    badgeRadius = width * 0.29;
    rows = [
      for (final (i, length) in const [0.56, 0.4].indexed)
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(
              size / 2,
              badge.dy + badgeRadius + height * (0.1 + i * 0.075),
            ),
            width: width * length,
            height: height * 0.036,
          ),
          Radius.circular(height),
        ),
    ];
    this.height = height;
  }

  late final RRect body, screen, island;
  late final Offset badge;
  late final double badgeRadius, height;
  late final List<RRect> rows;

  /// The "i" in the badge.
  Path get info {
    final r = badgeRadius;
    return Path()
      ..addOval(
        Rect.fromCircle(
          center: badge.translate(0, -r * 0.43),
          radius: r * 0.15,
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            badge.dx - r * 0.13,
            badge.dy - r * 0.16,
            badge.dx + r * 0.13,
            badge.dy + r * 0.56,
          ),
          Radius.circular(r * 0.13),
        ),
      );
  }

  /// Whether it is drawn big enough for the lines of information under the
  /// badge to read as lines.
  bool get showsRows => height >= 40;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('draws the app icon', () async {
    await writeIcons(
      AppIcon(
        background: (canvas, size) => fillGradient(canvas, size, _greens),
        foreground: (canvas, size, scale) {
          final phone = _Phone(size, scale);
          canvas
            ..drawRRect(
              phone.body.shift(Offset(0, phone.height * 0.03)),
              Paint()
                ..color = const Color(0x40135E33)
                ..maskFilter = MaskFilter.blur(
                  BlurStyle.normal,
                  phone.height * 0.035,
                ),
            )
            ..drawRRect(phone.body, Paint()..color = const Color(0xFFFFFFFF))
            ..drawRRect(phone.screen, Paint()..color = _screen)
            ..drawRRect(phone.island, Paint()..color = const Color(0xFF1C2A21))
            ..drawCircle(
              phone.badge,
              phone.badgeRadius,
              Paint()..color = _deepGreen,
            )
            ..drawPath(phone.info, Paint()..color = const Color(0xFFFFFFFF));
          if (phone.showsRows) {
            for (final row in phone.rows) {
              canvas.drawRRect(row, Paint()..color = _rows);
            }
          }
        },
        monochrome: (canvas, size, scale) {
          // The phone's outline, and the badge with its "i" cut out of it.
          final phone = _Phone(size, scale);
          final white = Paint()..color = const Color(0xFFFFFFFF);
          final clear = Paint()..blendMode = BlendMode.clear;
          canvas
            ..saveLayer(Offset.zero & Size.square(size), Paint())
            ..drawRRect(phone.body, white)
            ..drawRRect(phone.screen, clear)
            ..drawRRect(phone.island, white)
            ..drawCircle(phone.badge, phone.badgeRadius, white)
            ..drawPath(phone.info, clear);
          for (final row in phone.rows) {
            canvas.drawRRect(row, white);
          }
          canvas.restore();
        },
      ),
      root: Directory.current,
    );
  });
}

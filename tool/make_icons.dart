// Draws the app's icon and writes it for every platform:
//
//   flutter test tool/make_icons.dart
//
// A chip with an "i" on it, on mint.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'icons/icon_files.dart';

const _mint = [Color(0xFFE9FCEF), Color(0xFFAEE9C2)];
const _pins = Color(0xFF8FA39A);
const _body = Color(0xFF1E2B24);
const _die = Color(0xFF2DBE6C);
const _marker = Color(0xFF56665D);
const _white = Color(0xFFFFFFFF);

/// The chip, in a square [size] across, [scale] of it wide: in colour, or
/// [white] with its middle see-through but for the "i".
void _chip(Canvas canvas, double size, double scale, {bool white = false}) {
  canvas
    ..saveLayer(Offset.zero & Size.square(size), Paint())
    ..translate(size / 2, size / 2)
    ..scale(size * scale);

  // Four pins on each side, drawn turning round the chip.
  final pin = Paint()..color = white ? _white : _pins;
  for (var side = 0; side < 4; side++) {
    for (final t in const [-0.18, -0.06, 0.06, 0.18]) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          t - 0.03,
          -0.41,
          t + 0.03,
          -0.28,
          const Radius.circular(0.022),
        ),
        pin,
      );
    }
    canvas.rotate(math.pi / 2);
  }

  canvas
    ..drawRRect(
      RRect.fromLTRBR(-0.3, -0.3, 0.3, 0.3, const Radius.circular(0.08)),
      Paint()..color = white ? _white : _body,
    )
    ..drawRRect(
      RRect.fromLTRBR(-0.17, -0.17, 0.17, 0.17, const Radius.circular(0.045)),
      white ? (Paint()..blendMode = BlendMode.clear) : (Paint()..color = _die),
    )
    // The "i".
    ..drawCircle(const Offset(0, -0.085), 0.032, Paint()..color = _white)
    ..drawRRect(
      RRect.fromLTRBR(-0.027, -0.035, 0.027, 0.1, const Radius.circular(0.027)),
      Paint()..color = _white,
    );
  if (!white) {
    // The dot marking a chip's first pin.
    canvas.drawCircle(
      const Offset(-0.225, -0.225),
      0.022,
      Paint()..color = _marker,
    );
  }
  canvas.restore();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('draws the app icon', () async {
    await writeIcons(
      AppIcon(
        background: (canvas, size) => fillGradient(canvas, size, _mint),
        foreground: _chip,
        monochrome: (canvas, size, scale) =>
            _chip(canvas, size, scale, white: true),
        scale: 0.8,
      ),
      root: Directory.current,
    );
  });
}

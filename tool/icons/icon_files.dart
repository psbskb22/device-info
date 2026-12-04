import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Draws into a square canvas [size] pixels across.
typedef DrawLayer = void Function(Canvas canvas, double size);

/// Draws the icon's picture into a square canvas [size] pixels across, its
/// main part about [scale] of the square wide, in the middle.
typedef DrawPicture = void Function(Canvas canvas, double size, double scale);

/// An app icon, in the layers platforms ask for.
final class AppIcon {
  const AppIcon({
    required this.background,
    required this.foreground,
    required this.monochrome,
    this.scale = 0.74,
    this.smallScale = 0.92,
  });

  /// What fills the icon, edge to edge.
  final DrawLayer background;

  /// The picture in front of [background].
  final DrawPicture foreground;

  /// [foreground] in white alone: Android's themed icon.
  final DrawPicture monochrome;

  /// How much of the icon the picture fills.
  final double scale;

  /// How much it fills at 32 pixels and less, where detail is lost: more.
  final double smallScale;

  double scaleFor(double size) => size <= 32 ? smallScale : scale;
}

/// The shapes an icon takes.
enum _Shape {
  /// Edge to edge: the system rounds it (iOS), or it may be cut to any
  /// shape inside the middle four fifths (web's maskable icons).
  square,

  /// A rounded square filling the image: Windows, web, older Android.
  rounded,

  /// macOS's rounded square, with room and a shadow round it.
  mac,
}

/// Writes [icon] in every size and format the Flutter project at [root]
/// uses: Android (adaptive, themed and older), iOS, macOS, web and Windows.
Future<void> writeIcons(AppIcon icon, {required Directory root}) async {
  String at(String path) => '${root.path}/$path';

  // Android: an adaptive icon, its layers on a 108 dp canvas of which 72 dp
  // shows, and the whole icon for launchers older than Android 8.
  const densities = {
    'mdpi': 1.0,
    'hdpi': 1.5,
    'xhdpi': 2.0,
    'xxhdpi': 3.0,
    'xxxhdpi': 4.0,
  };
  // The picture as big in the 72 dp that shows as on the other platforms.
  final adaptiveScale = icon.scale * 72 / 108;
  for (final MapEntry(key: density, value: factor) in densities.entries) {
    final folder = at('android/app/src/main/res/mipmap-$density');
    final layer = (108 * factor).round();
    await _write('$folder/ic_launcher_background.png', layer, icon.background);
    await _write(
      '$folder/ic_launcher_foreground.png',
      layer,
      (c, s) => icon.foreground(c, s, adaptiveScale),
    );
    await _write(
      '$folder/ic_launcher_monochrome.png',
      layer,
      (c, s) => icon.monochrome(c, s, adaptiveScale),
    );
    await _write(
      '$folder/ic_launcher.png',
      (48 * factor).round(),
      (c, s) => _paint(icon, c, s, _Shape.rounded),
    );
  }
  final adaptive = File(
    at('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml'),
  );
  await adaptive.parent.create(recursive: true);
  await adaptive.writeAsString('''
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
''');

  // iOS: edge to edge and with no transparency at all, as the App Store asks.
  const ios = {
    'Icon-App-20x20@1x.png': 20,
    'Icon-App-20x20@2x.png': 40,
    'Icon-App-20x20@3x.png': 60,
    'Icon-App-29x29@1x.png': 29,
    'Icon-App-29x29@2x.png': 58,
    'Icon-App-29x29@3x.png': 87,
    'Icon-App-40x40@1x.png': 40,
    'Icon-App-40x40@2x.png': 80,
    'Icon-App-40x40@3x.png': 120,
    'Icon-App-60x60@2x.png': 120,
    'Icon-App-60x60@3x.png': 180,
    'Icon-App-76x76@1x.png': 76,
    'Icon-App-76x76@2x.png': 152,
    'Icon-App-83.5x83.5@2x.png': 167,
    'Icon-App-1024x1024@1x.png': 1024,
  };
  for (final MapEntry(key: name, value: size) in ios.entries) {
    await _write(
      at('ios/Runner/Assets.xcassets/AppIcon.appiconset/$name'),
      size,
      (c, s) => _paint(icon, c, s, _Shape.square),
      opaque: true,
    );
  }

  // macOS.
  for (final size in const [16, 32, 64, 128, 256, 512, 1024]) {
    await _write(
      at('macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$size.png'),
      size,
      (c, s) => _paint(icon, c, s, _Shape.mac),
    );
  }

  // Web: the tab's icon, the installed app's, and ones to cut to shape.
  await _write(
    at('web/favicon.png'),
    32,
    (c, s) => _paint(icon, c, s, _Shape.rounded),
  );
  for (final size in const [192, 512]) {
    await _write(
      at('web/icons/Icon-$size.png'),
      size,
      (c, s) => _paint(icon, c, s, _Shape.rounded),
    );
    await _write(
      at('web/icons/Icon-maskable-$size.png'),
      size,
      // Anything outside a circle four fifths across may be cut off: the
      // picture a little smaller, to stay inside it.
      (c, s) => _paint(icon, c, s, _Shape.square, scale: icon.scale * 0.88),
    );
  }

  // Windows: one .ico holding every size, each a PNG.
  final sizes = const [16, 20, 24, 32, 40, 48, 64, 96, 128, 256];
  final pngs = [
    for (final size in sizes)
      await _png(size, (c, s) => _paint(icon, c, s, _Shape.rounded)),
  ];
  await File(at('windows/runner/resources/app_icon.ico'))
      .writeAsBytes(_ico(sizes, pngs));
}

/// The whole icon in [shape].
void _paint(
  AppIcon icon,
  Canvas canvas,
  double size,
  _Shape shape, {
  double? scale,
}) {
  final picture = scale ?? icon.scaleFor(size);
  switch (shape) {
    case _Shape.square:
      icon.background(canvas, size);
      icon.foreground(canvas, size, picture);
    case _Shape.rounded:
      final tile = RRect.fromRectAndRadius(
        Offset.zero & Size.square(size),
        Radius.circular(size * 0.225),
      );
      canvas
        ..save()
        ..clipRRect(tile);
      icon.background(canvas, size);
      icon.foreground(canvas, size, picture);
      canvas.restore();
    case _Shape.mac:
      // Apple's grid: an 824 square in 1024, a little above the middle.
      final body = size * 824 / 1024;
      final left = (size - body) / 2;
      final top = left - size * 6 / 1024;
      final tile = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, body, body),
        Radius.circular(body * 0.225),
      );
      canvas.drawRRect(
        tile.shift(Offset(0, size * 10 / 1024)),
        Paint()
          ..color = const Color(0x4D000000)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 10 / 1024),
      );
      canvas
        ..save()
        ..clipRRect(tile)
        ..translate(left, top);
      final scaled = icon.scaleFor(body);
      icon.background(canvas, body);
      icon.foreground(canvas, body, scale ?? scaled);
      canvas.restore();
  }
}

Future<Uint8List> _png(int size, DrawLayer draw, {bool opaque = false}) async {
  final recorder = PictureRecorder();
  draw(Canvas(recorder), size.toDouble());
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  final data = await image.toByteData(format: ImageByteFormat.rawStraightRgba);
  image.dispose();
  return encodePng(data!.buffer.asUint8List(), size, size, alpha: !opaque);
}

Future<void> _write(
  String path,
  int size,
  DrawLayer draw, {
  bool opaque = false,
}) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(await _png(size, draw, opaque: opaque));
}

/// [rgba] (straight, not premultiplied) as a PNG; without [alpha], only its
/// colours.
Uint8List encodePng(
  Uint8List rgba,
  int width,
  int height, {
  bool alpha = true,
}) {
  final channels = alpha ? 4 : 3;
  final rows = Uint8List(height * (1 + width * channels));
  var o = 0;
  for (var y = 0; y < height; y++) {
    rows[o++] = 0; // No filter.
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      for (var c = 0; c < channels; c++) {
        rows[o++] = rgba[i + c];
      }
    }
  }
  final out = BytesBuilder()
    ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    final body = Uint8List.fromList([...type.codeUnits, ...data]);
    out
      ..add(_u32(data.length))
      ..add(body)
      ..add(_u32(_crc32(body)));
  }

  chunk('IHDR', [
    ..._u32(width),
    ..._u32(height),
    8, // Bits a channel.
    alpha ? 6 : 2, // RGBA, or RGB.
    0,
    0,
    0,
  ]);
  chunk('IDAT', ZLibEncoder(level: 9).convert(rows));
  chunk('IEND', const []);
  return out.takeBytes();
}

/// An .ico holding [pngs], one for each of [sizes].
Uint8List _ico(List<int> sizes, List<Uint8List> pngs) {
  final out = BytesBuilder()
    ..add(_u16le(0))
    ..add(_u16le(1)) // An icon.
    ..add(_u16le(sizes.length));
  var offset = 6 + 16 * sizes.length;
  for (var i = 0; i < sizes.length; i++) {
    final side = sizes[i] >= 256 ? 0 : sizes[i];
    out
      ..add([side, side, 0, 0])
      ..add(_u16le(1)) // Planes.
      ..add(_u16le(32)) // Bits a pixel.
      ..add(_u32le(pngs[i].length))
      ..add(_u32le(offset));
    offset += pngs[i].length;
  }
  for (final png in pngs) {
    out.add(png);
  }
  return out.takeBytes();
}

List<int> _u32(int v) => [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255];
List<int> _u32le(int v) => [
  v & 255,
  v >> 8 & 255,
  v >> 16 & 255,
  v >> 24 & 255,
];
List<int> _u16le(int v) => [v & 255, v >> 8 & 255];

final List<int> _crcTable = List.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 255] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}

/// A vertical gradient filling a square [size] across, [colors] top to
/// bottom.
void fillGradient(Canvas canvas, double size, List<Color> colors) {
  final rect = Offset.zero & Size.square(size);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = Gradient.linear(rect.topLeft, rect.bottomRight, colors, [
        for (var i = 0; i < colors.length; i++)
          i / math.max(1, colors.length - 1),
      ]),
  );
}

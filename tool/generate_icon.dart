// Generates the GreatLLM launcher icon (a monochrome lightning bolt) so we
// don't need an external design asset. Run with: dart run tool/generate_icon.dart
// then: dart run flutter_launcher_icons
import 'dart:io';

import 'package:image/image.dart' as img;

const int size = 1024;
final bg = img.ColorRgb8(0x11, 0x11, 0x11);
final mark = img.ColorRgb8(0xF4, 0xF4, 0xF2);

/// Lightning-bolt polygon, normalised to a [box] rect then mapped to pixels.
List<img.Point> _bolt(double x0, double y0, double w, double h) {
  const pts = <List<double>>[
    [0.62, 0.00],
    [0.18, 0.52],
    [0.45, 0.52],
    [0.35, 1.00],
    [0.82, 0.42],
    [0.55, 0.42],
    [0.66, 0.00],
  ];
  return [
    for (final p in pts) img.Point(x0 + p[0] * w, y0 + p[1] * h),
  ];
}

void main() {
  Directory('assets/icon').createSync(recursive: true);

  // Full icon: dark rounded backdrop + bolt (legacy / iOS-style).
  final full = img.Image(width: size, height: size);
  img.fill(full, color: bg);
  img.fillPolygon(full, vertices: _bolt(348, 232, 330, 560), color: mark);
  File('assets/icon/icon.png').writeAsBytesSync(img.encodePng(full));

  // Adaptive foreground: transparent bg, bolt kept inside the ~60% safe zone
  // so the system mask (circle/squircle) never crops it.
  final fg = img.Image(width: size, height: size, numChannels: 4);
  img.fill(fg, color: img.ColorRgba8(0, 0, 0, 0));
  img.fillPolygon(fg, vertices: _bolt(412, 290, 244, 440), color: mark);
  File('assets/icon/icon_foreground.png').writeAsBytesSync(img.encodePng(fg));

  stdout.writeln('Wrote assets/icon/icon.png + icon_foreground.png');
}

// Builds assets/branding/ from the supplied Heliolytics brand pack
// (heliolytics-brand-assets.zip, unpacked). No geometry is redrawn: every
// path and pixel comes from the pack.
//
// In-app SVGs (assets/branding/), drawn by TdBrandMark through flutter_svg:
// - symbol-white.svg, symbol-black.svg: the pack's files as they are.
// - symbol.svg, wordmark.svg: the pack's -dark colour files without their
//   charcoal background plate, so they sit on any dark surface.
// - wordmark*.svg: the symbol's nested <svg> element, which flutter_svg does
//   not draw, rewritten as the equal <g transform>.
//
// Launcher and splash sources (assets/branding/launcher/). Every raster in the
// pack draws the mark's bounds 32/512 of the box above centre; these only
// move and scale the pack's own pixels:
// - icon-foreground.png, icon-monochrome.png: the pack's 432 px adaptive
//   layers, moved down whole pixels until the mark's bounds sit on the canvas
//   centre (lossless).
// - app-icon.png: the legacy (pre Android 8) icon, the pack's 2048 px
//   transparent symbol on charcoal at the pack's legacy icon scale, centred.
// - splash-icon.png: the same symbol on a 1152 px transparent canvas (the
//   Android 12 splash icon size) at the adaptive launcher icon's final scale,
//   centred, so the splash and the launcher icon match.
//
// Regenerate:
//   fvm dart run tool/branding/build_launcher_sources.dart <unpacked-pack-dir>
//   fvm dart run flutter_launcher_icons
//   fvm dart run flutter_native_splash:create
import 'dart:io';

import 'package:image/image.dart' as img;

const String _branding = 'assets/branding';
const String _out = '$_branding/launcher';

/// The brand charcoal behind the legacy icon (#121310).
final img.Color _charcoal = img.ColorRgb8(0x12, 0x13, 0x10);

/// Keep equal to `adaptive_icon_foreground_inset` (percent) in
/// flutter_launcher_icons.yaml.
const double _foregroundInset = 0.07;

const int _legacySize = 1024;
const int _splashSize = 1152;

typedef _Bounds = ({int x, int y, int w, int h});

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln(
      'usage: dart run tool/branding/build_launcher_sources.dart <pack-dir>',
    );
    exit(64);
  }
  final pack = args.single;
  _writeSvgs('$pack/logos');

  final foreground = _read(
    '$pack/android/adaptive-icon/ic_launcher_foreground.png',
  );
  final monochrome = _read(
    '$pack/android/adaptive-icon/ic_launcher_monochrome.png',
  );
  final legacy = _read('$pack/android/mipmap-xxxhdpi/ic_launcher.png');
  final symbol = _read('$pack/png/transparent/symbol-2048.png');

  _write('icon-foreground.png', _centred(foreground));
  _write('icon-monochrome.png', _centred(monochrome));

  final markBounds = _bounds(symbol, _opaque);
  final mark = img.copyCrop(
    symbol,
    x: markBounds.x,
    y: markBounds.y,
    width: markBounds.w,
    height: markBounds.h,
  );
  final legacyMark = _bounds(legacy, _notCharcoal);
  _write(
    'app-icon.png',
    _placed(
      mark,
      size: _legacySize,
      markHeight: legacyMark.h / legacy.height,
      background: _charcoal,
    ),
  );
  final foregroundMark = _bounds(foreground, _opaque);
  _write(
    'splash-icon.png',
    _placed(
      mark,
      size: _splashSize,
      markHeight:
          foregroundMark.h / foreground.height * (1 - 2 * _foregroundInset),
    ),
  );
}

void _writeSvgs(String logos) {
  String read(String name) => File('$logos/$name.svg').readAsStringSync();
  final svgs = {
    'symbol': _withoutPlate(read('symbol-dark')),
    'symbol-white': read('symbol-white'),
    'symbol-black': read('symbol-black'),
    'wordmark': _flattened(_withoutPlate(read('wordmark-dark'))),
    'wordmark-white': _flattened(read('wordmark-white')),
    'wordmark-black': _flattened(read('wordmark-black')),
  };
  for (final MapEntry(:key, :value) in svgs.entries) {
    File('$_branding/$key.svg')
      ..createSync(recursive: true)
      ..writeAsStringSync(value);
    stdout.writeln('$_branding/$key.svg');
  }
}

/// [svg] without its one full-size charcoal background rectangle.
String _withoutPlate(String svg) {
  final plate = RegExp(r'<rect width="[\d.]+" height="[\d.]+" fill="#121310"/>');
  if (plate.allMatches(svg).length != 1) {
    throw const FormatException('Expected one charcoal plate');
  }
  return svg.replaceFirst(plate, '');
}

/// [svg] with each nested `<svg>` viewport rewritten as the group transform
/// that draws it the same way (uniform scale, so no aspect-ratio offset).
String _flattened(String svg) {
  final nested = RegExp(
    r'<svg x="([\d.]+)" y="([\d.]+)" width="([\d.]+)" height="([\d.]+)" '
    r'viewBox="0 0 ([\d.]+) ([\d.]+)">(.*?)</svg>',
  );
  if (!nested.hasMatch(svg)) {
    throw const FormatException('Expected a nested <svg> symbol');
  }
  return svg.replaceAllMapped(nested, (m) {
    final [x, y, w, h, vw, vh] = [
      for (var i = 1; i <= 6; i++) double.parse(m[i]!),
    ];
    if (w / vw != h / vh) {
      throw const FormatException('Nested <svg> scales unevenly');
    }
    return '<g transform="translate(${_n(x)} ${_n(y)}) scale(${w / vw})">'
        '${m[7]}</g>';
  });
}

String _n(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

img.Image _read(String path) {
  final image = img.decodePng(File(path).readAsBytesSync());
  if (image == null) throw FormatException('Not a PNG: $path');
  return image.convert(numChannels: 4);
}

void _write(String name, img.Image image) {
  File('$_out/$name')
    ..createSync(recursive: true)
    ..writeAsBytesSync(img.encodePng(image));
  stdout.writeln('$_out/$name ${image.width}x${image.height}');
}

bool _opaque(img.Pixel p) => p.a > 0;

bool _notCharcoal(img.Pixel p) =>
    p.r != _charcoal.r || p.g != _charcoal.g || p.b != _charcoal.b;

/// The smallest box holding every pixel [test] accepts.
_Bounds _bounds(img.Image image, bool Function(img.Pixel) test) {
  var left = image.width, top = image.height, right = -1, bottom = -1;
  for (final p in image) {
    if (!test(p)) continue;
    if (p.x < left) left = p.x;
    if (p.x > right) right = p.x;
    if (p.y < top) top = p.y;
    if (p.y > bottom) bottom = p.y;
  }
  if (right < 0) throw StateError('No mark found');
  return (x: left, y: top, w: right - left + 1, h: bottom - top + 1);
}

/// [layer] moved by whole pixels so the mark's bounds sit on the centre.
img.Image _centred(img.Image layer) {
  final b = _bounds(layer, _opaque);
  final dx = ((layer.width - b.w) / 2).round() - b.x;
  final dy = ((layer.height - b.h) / 2).round() - b.y;
  final out = img.Image(
    width: layer.width,
    height: layer.height,
    numChannels: 4,
  );
  for (final p in layer) {
    if (p.a == 0) continue;
    out.setPixel(p.x + dx, p.y + dy, p);
  }
  return out;
}

/// [mark] scaled to [markHeight] of a [size] square and centred on it, over
/// [background] when given, else on transparency.
img.Image _placed(
  img.Image mark, {
  required int size,
  required double markHeight,
  img.Color? background,
}) {
  final h = (size * markHeight).round();
  final w = (mark.width * h / mark.height).round();
  final scaled = img.copyResize(
    mark,
    width: w,
    height: h,
    interpolation: img.Interpolation.average,
  );
  final canvas = img.Image(
    width: size,
    height: size,
    numChannels: background == null ? 4 : 3,
  );
  if (background != null) img.fill(canvas, color: background);
  return img.compositeImage(
    canvas,
    scaled,
    dstX: (size - w) ~/ 2,
    dstY: (size - h) ~/ 2,
    blend: background == null ? img.BlendMode.direct : img.BlendMode.alpha,
  );
}

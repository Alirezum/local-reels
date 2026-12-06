import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Generates the Local Reels launcher icon set.
///
/// The mark is a warm amber film reel with six sprocket holes and a linen play
/// triangle on a near-black ground. Run from `mobile/`:
///
/// ```bash
/// dart run tool/generate_app_icons.dart
/// ```
void main() {
  final root = Directory.current.path;
  final android = '$root/android/app/src/main/res';
  final ios = '$root/ios/Runner/Assets.xcassets/AppIcon.appiconset';

  const androidSizes = <String, int>{
    'mipmap-mdpi': 48,
    'mipmap-hdpi': 72,
    'mipmap-xhdpi': 96,
    'mipmap-xxhdpi': 144,
    'mipmap-xxxhdpi': 192,
  };

  for (final entry in androidSizes.entries) {
    final size = entry.value;
    final dir = Directory('$android/${entry.key}')..createSync(recursive: true);
    _writePng(
      '${dir.path}/ic_launcher.png',
      size,
      _IconRenderer(size: size).render(),
      withAlpha: false,
    );
    _writePng(
      '${dir.path}/ic_launcher_round.png',
      size,
      _IconRenderer(size: size).render(),
      withAlpha: false,
    );
    _writePng(
      '${dir.path}/ic_launcher_foreground.png',
      size,
      _IconRenderer(size: size, foreground: true).render(),
    );
  }

  final iosSizes = <String, int>{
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
  final iosDir = Directory(ios)..createSync(recursive: true);
  for (final entry in iosSizes.entries) {
    _writePng(
      '${iosDir.path}/${entry.key}',
      entry.value,
      _IconRenderer(size: entry.value).render(),
      withAlpha: false,
    );
  }

  stdout.writeln('Generated Android and iOS launcher icons.');
}

class _IconRenderer {
  _IconRenderer({required this.size, this.foreground = false});

  final int size;
  final bool foreground;

  static const int _samples = 4;
  static const double _markScale = 0.90;

  Uint8List render() {
    final n = size * _samples;
    final out = Uint8List(size * size * 4);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        var r = 0.0;
        var g = 0.0;
        var b = 0.0;
        var a = 0.0;
        for (var sy = 0; sy < _samples; sy++) {
          for (var sx = 0; sx < _samples; sx++) {
            final fx = (x * _samples + sx + 0.5) / n;
            final fy = (y * _samples + sy + 0.5) / n;
            final color = _sample(fx, fy);
            r += color.r * color.a;
            g += color.g * color.a;
            b += color.b * color.a;
            a += color.a;
          }
        }
        final index = (y * size + x) * 4;
        final samples = _samples * _samples;
        final alpha = a / samples;
        if (alpha <= 0) {
          continue;
        }
        out[index] = ((r / a) * 255).round().clamp(0, 255);
        out[index + 1] = ((g / a) * 255).round().clamp(0, 255);
        out[index + 2] = ((b / a) * 255).round().clamp(0, 255);
        out[index + 3] = (alpha * 255).round().clamp(0, 255);
      }
    }
    return out;
  }

  _Color _sample(double x, double y) {
    if (foreground) {
      return _mark(x, y, scale: _markScale);
    }
    var color = _background(x, y);
    final mark = _mark(x, y);
    if (mark.a > 0) {
      color = _over(color, mark);
    }
    return color;
  }

  _Color _background(double x, double y) {
    var r = 0.047;
    var g = 0.043;
    var b = 0.039;

    final dx = x - 0.38;
    final dy = y - 0.30;
    final distance = math.sqrt(dx * dx + dy * dy);
    final glow = math.pow(math.max(0.0, 1 - distance / 0.85), 2).toDouble();
    r += 0.17 * glow;
    g += 0.115 * glow;
    b += 0.06 * glow;

    final vx = (x - 0.5) * 2;
    final vy = (y - 0.5) * 2;
    final vignette = math.max(0.0, math.sqrt(vx * vx + vy * vy) - 0.55) / 0.85;
    final shade = 1 - 0.28 * vignette;
    return _Color(r * shade, g * shade, b * shade, 1);
  }

  _Color _mark(double x, double y, {double scale = 1}) {
    final cx = 0.5;
    final cy = 0.5;
    final dx = (x - cx) / scale;
    final dy = (y - cy) / scale;
    final nx = cx + dx;
    final ny = cy + dy;
    final distance = math.sqrt(dx * dx + dy * dy);

    const outer = 0.355;
    const holeOrbit = 0.215;
    const holeRadius = 0.052;

    if (distance > outer) {
      return _transparent;
    }

    // Six reel windows punched through the amber disc.
    for (var i = 0; i < 6; i++) {
      final angle = -math.pi / 2 + i * math.pi / 3;
      final hx = cx + math.cos(angle) * holeOrbit;
      final hy = cy + math.sin(angle) * holeOrbit;
      final hdx = nx - hx;
      final hdy = ny - hy;
      if (hdx * hdx + hdy * hdy <= holeRadius * holeRadius) {
        return _transparent;
      }
    }

    if (_triangle(nx, ny, 0, 0)) {
      return const _Color(0.941, 0.922, 0.890, 1);
    }
    // Soft drop shadow under the play mark.
    if (_triangle(nx, ny, 0.008, 0.010)) {
      return _Color(0, 0, 0, 0.30);
    }

    return _amber(ny);
  }

  bool _triangle(double x, double y, double dx, double dy) {
    const ax = 0.442;
    const ayTop = 0.398;
    const ayBottom = 0.602;
    const tipX = 0.612;
    final px = x - dx;
    final py = y - dy;
    if (px < ax || px > tipX) {
      return false;
    }
    final t = (px - ax) / (tipX - ax);
    final top = ayTop + (0.5 - ayTop) * t;
    final bottom = ayBottom + (0.5 - ayBottom) * t;
    return py >= top && py <= bottom;
  }

  _Color _amber(double y) {
    final t = ((y - 0.16) / 0.68).clamp(0.0, 1.0);
    final r = 0.965 + (0.827 - 0.965) * t;
    final g = 0.753 + (0.510 - 0.753) * t;
    final b = 0.416 + (0.165 - 0.416) * t;
    return _Color(r, g, b, 1);
  }

  _Color _over(_Color base, _Color top) {
    final a = top.a;
    return _Color(
      top.r * a + base.r * (1 - a),
      top.g * a + base.g * (1 - a),
      top.b * a + base.b * (1 - a),
      1,
    );
  }
}

const _transparent = _Color(0, 0, 0, 0);

class _Color {
  const _Color(this.r, this.g, this.b, this.a);
  final double r;
  final double g;
  final double b;
  final double a;
}

void _writePng(
  String path,
  int width,
  Uint8List rgba, {
  bool withAlpha = true,
}) {
  final height = width;
  final channels = withAlpha ? 4 : 3;
  final raw = Uint8List(height * (width * channels + 1));
  var offset = 0;
  for (var y = 0; y < height; y++) {
    raw[offset++] = 0;
    final row = y * width * 4;
    for (var x = 0; x < width; x++) {
      final index = row + x * 4;
      raw[offset++] = rgba[index];
      raw[offset++] = rgba[index + 1];
      raw[offset++] = rgba[index + 2];
      if (withAlpha) {
        raw[offset++] = rgba[index + 3];
      }
    }
  }
  final compressed = ZLibEncoder(level: 9).convert(raw);
  final output = BytesBuilder();
  output.add(const [137, 80, 78, 71, 13, 10, 26, 10]);

  void chunk(String type, List<int> data) {
    final typeBytes = ascii.encode(type);
    final length = ByteData(4)..setUint32(0, data.length);
    final crcBytes = Uint8List(typeBytes.length + data.length)
      ..setAll(0, typeBytes)
      ..setAll(typeBytes.length, data);
    final crc = ByteData(4)..setUint32(0, _crc32(crcBytes));
    output.add(length.buffer.asUint8List());
    output.add(typeBytes);
    output.add(data);
    output.add(crc.buffer.asUint8List());
  }

  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, withAlpha ? 6 : 2)
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  chunk('IHDR', header.buffer.asUint8List());
  chunk('IDAT', compressed);
  chunk('IEND', const []);
  File(path).writeAsBytesSync(output.takeBytes());
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

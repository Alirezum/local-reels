import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

const _androidSizes = <String, int>{
  'mipmap-mdpi': 48,
  'mipmap-hdpi': 72,
  'mipmap-xhdpi': 96,
  'mipmap-xxhdpi': 144,
  'mipmap-xxxhdpi': 192,
};

const _iosSizes = <String, int>{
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

void main() {
  test('Android launcher assets exist at the declared density sizes', () {
    for (final entry in _androidSizes.entries) {
      final directory = 'android/app/src/main/res/${entry.key}';
      _expectPngSize('$directory/ic_launcher.png', entry.value);
      _expectPngSize('$directory/ic_launcher_round.png', entry.value);
      _expectPngSize('$directory/ic_launcher_foreground.png', entry.value);
    }
  });

  test('iOS app icons exist at the declared point sizes', () {
    const directory = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    for (final entry in _iosSizes.entries) {
      _expectPngSize('$directory/${entry.key}', entry.value);
    }
  });

  test('iOS icons are opaque RGB and the adaptive foreground keeps alpha', () {
    const iosDirectory = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    for (final name in _iosSizes.keys) {
      final bytes = File('$iosDirectory/$name').readAsBytesSync();
      expect(bytes[25], 2, reason: '$name must not have an alpha channel');
    }
    for (final density in _androidSizes.keys) {
      final bytes = File(
        'android/app/src/main/res/$density/ic_launcher_foreground.png',
      ).readAsBytesSync();
      expect(bytes[25], 6, reason: '$density foreground must be RGBA');
    }
  });

  test(
    'Android manifest and adaptive icons reference the generated assets',
    () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:icon="@mipmap/ic_launcher"'));
      expect(
        manifest,
        contains('android:roundIcon="@mipmap/ic_launcher_round"'),
      );

      for (final name in const ['ic_launcher', 'ic_launcher_round']) {
        final adaptive = File(
          'android/app/src/main/res/mipmap-anydpi-v26/$name.xml',
        );
        expect(adaptive.existsSync(), isTrue, reason: adaptive.path);
        final xml = adaptive.readAsStringSync();
        expect(xml, contains('@color/ic_launcher_background'));
        expect(xml, contains('@mipmap/ic_launcher_foreground'));
      }

      final colors = File('android/app/src/main/res/values/colors.xml')
          .readAsStringSync();
      expect(colors, contains('ic_launcher_background'));
      expect(colors, contains('#0C0B0A'));
    },
  );
}

void _expectPngSize(String path, int size) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: path);
  final bytes = file.readAsBytesSync();
  expect(bytes.length, greaterThan(24), reason: path);
  final data = ByteData.sublistView(bytes);
  expect(data.getUint32(0), 0x89504E47, reason: '$path is not a PNG');
  expect(data.getUint32(16), size, reason: '$path width');
  expect(data.getUint32(20), size, reason: '$path height');
}

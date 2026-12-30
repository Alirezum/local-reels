import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android launch resources use the dark canvas in light and night', () {
    final colors = File('android/app/src/main/res/values/colors.xml')
        .readAsStringSync();
    expect(
      colors,
      matches(
        RegExp(
          r'<color name="launch_background">#0C0B0A</color>',
          caseSensitive: false,
        ),
      ),
    );

    for (final path in const [
      'android/app/src/main/res/values/styles.xml',
      'android/app/src/main/res/values-night/styles.xml',
    ]) {
      final xml = File(path).readAsStringSync();
      expect(xml, isNot(contains('Theme.Light')), reason: path);
      expect(xml, contains('Theme.Black.NoTitleBar'), reason: path);
      expect(xml, contains('@drawable/launch_background'), reason: path);
      expect(xml, contains('@color/launch_background'), reason: path);
    }

    for (final path in const [
      'android/app/src/main/res/drawable/launch_background.xml',
      'android/app/src/main/res/drawable-v21/launch_background.xml',
    ]) {
      final xml = File(path).readAsStringSync();
      expect(xml, contains('@color/launch_background'), reason: path);
      expect(xml, isNot(contains('@android:color/white')), reason: path);
      expect(xml, isNot(contains('?android:colorBackground')), reason: path);
    }
  });

  test('iOS launch storyboard uses the dark canvas background', () {
    final xml = File('ios/Runner/Base.lproj/LaunchScreen.storyboard')
        .readAsStringSync();
    final match = RegExp(r'<color key="backgroundColor"([^>]*)/>')
        .firstMatch(xml);
    expect(match, isNotNull);
    final attrs = match!.group(1)!;
    double component(String name) {
      final value = RegExp('$name="([^"]+)"').firstMatch(attrs);
      expect(value, isNotNull, reason: 'missing $name');
      return double.parse(value!.group(1)!);
    }

    expect((component('red') * 255).round(), 0x0C);
    expect((component('green') * 255).round(), 0x0B);
    expect((component('blue') * 255).round(), 0x0A);
    expect(component('alpha'), 1.0);
  });

  test('release manifest keeps local media permissions without INTERNET', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final permissions = RegExp(r'android:name="([^"]+)"')
        .allMatches(manifest)
        .map((match) => match.group(1)!)
        .toSet();

    expect(permissions.contains('android.permission.INTERNET'), isFalse);
    expect(
      permissions,
      containsAll(const [
        'android.permission.READ_EXTERNAL_STORAGE',
        'android.permission.READ_MEDIA_IMAGES',
        'android.permission.READ_MEDIA_VIDEO',
        'android.permission.READ_MEDIA_VISUAL_USER_SELECTED',
      ]),
    );
  });
}

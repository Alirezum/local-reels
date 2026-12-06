# Quickstart: Mobile Launcher Icon and Exit Guard

**Feature**: `008-mobile-icon-exit-guard`

## Prerequisites

```bash
cd mobile
export PATH="/opt/toolchains/flutter/bin:$PATH"
```

The repository is offline. Use `--no-pub` after the existing package resolution.

## Regenerate the launcher icons

```bash
cd mobile
dart run tool/generate_app_icons.dart
```

This overwrites:

- `android/app/src/main/res/mipmap-*/ic_launcher.png`
- `android/app/src/main/res/mipmap-*/ic_launcher_round.png`
- `android/app/src/main/res/mipmap-*/ic_launcher_foreground.png`
- `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-*.png`

It uses only the Dart SDK; no network access or image package is required.

## Automated verification

```bash
cd mobile
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
flutter test --no-pub
```

Focused suites:

```bash
flutter test --no-pub test/features/exit_guard_test.dart
flutter test --no-pub test/assets/app_icons_test.dart
```

## Manual phone checklist

### Icon

1. Install the APK on Android 10+.
2. Confirm the launcher shows the amber reel-and-play mark, not the Flutter logo.
3. Long-press the icon and confirm the round/adaptive mask does not clip the reel.
4. If a launcher supports themed icons, confirm the icon still reads without text.
5. On iOS, confirm the app icon appears at home-screen and Settings sizes.

### Exit guard

1. Open the feed and start a video.
2. Press Back once; confirm "Press back again to exit" appears and the feed stays.
3. Press Back again within two seconds; confirm the app closes.
4. Reopen the app, press Back once, wait three seconds, then press Back again;
   confirm the hint appears again instead of exiting.
5. Open Settings, Hidden items, the daily batch, and the dashboard; press Back
   once on each; confirm each screen closes without exiting the app.
6. Open a dialog or bottom sheet; press Back; confirm only that surface closes.
7. Enable TalkBack; confirm the hint is announced and playback is not paused.
8. Set large text; confirm the hint wraps and remains readable.

## Build the APK

```bash
cd mobile
export ANDROID_HOME=/opt/android-sdk
flutter build apk --release --no-pub
cp build/app/outputs/flutter-apk/app-release.apk ../dist/local-reels-0.7.0.apk
sha256sum ../dist/local-reels-0.7.0.apk
```

If Gradle cannot resolve the cached Flutter engine artifacts, start the local
Flutter Maven mirror used by the previous build:

```bash
python3 -m http.server 8765 --bind 127.0.0.1 \
  --directory /tmp/opencode/flutter-repo
export FLUTTER_STORAGE_BASE_URL=http://127.0.0.1:8765
flutter build apk --release --no-pub
```

Stop the mirror after the build.

Verify offline:

```bash
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump permissions \
  build/app/outputs/flutter-apk/app-release.apk
```

The output must not contain `android.permission.INTERNET`.

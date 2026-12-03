# Quickstart: Native Offline Reels App

**Feature**: `003-native-reels-mvp`

This guide covers building, testing, installing, and smoke-testing the Flutter app in
`mobile/`. The web app and backend are not involved and remain unchanged.

## Prerequisites

- Flutter stable 3.50+ with Dart 3.14+ (`flutter --version`)
- Android: JDK 17, Android SDK platform 36, build-tools 36.0.0, platform-tools
- iOS: macOS with Xcode 16+, CocoaPods, an iOS 15+ simulator or device
- A phone or emulator with photos and videos in the system library

The app has no server, account, or network requirement.

## Setup

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
```

## Run

```bash
# Android device or emulator
flutter devices
flutter run -d <device-id>

# iOS simulator or device (macOS)
flutter run -d <device-id>
```

On first launch:

1. Read the offline explanation and grant photo/video access.
2. Choose "All media" or one album.
3. Wait for the first index batch; the feed opens automatically.
4. Swipe vertically, tap to pause/resume a video, and use the mute, heart, and hide
   controls.

## Build the APK

```bash
cd mobile
flutter build apk --release
ls -lh build/app/outputs/flutter-apk/app-release.apk
```

The default Android template signs release builds with the debug keystore so the APK
is installable for local testing. For distribution, create a keystore and configure
`android/key.properties` as documented by Flutter; never commit the keystore or
passwords.

Install on a connected device:

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## Test gates

```bash
cd mobile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Device/integration checks (require a device):

```bash
flutter test integration_test/app_test.dart
```

## Manual smoke checklist

- [ ] First launch explains access, requests permission, and lists albums.
- [ ] Choosing the whole library opens the feed on the first item.
- [ ] Choosing an album limits the feed to that album.
- [ ] Videos autoplay muted, loop, and pause/rewind when swiped away.
- [ ] Photos display full-screen without playback controls.
- [ ] Tap toggles play/pause; mute persists across videos and restarts.
- [ ] Weighted order favors never-watched items; random order still covers the library.
- [ ] Reaching the end starts a new round without repeating the last item first.
- [ ] Heart persists after restart; hide removes the item immediately.
- [ ] Hidden list shows hidden items and restore returns them to the feed.
- [ ] Watch time stops on pause and background; a 30-second gap starts a new view.
- [ ] Airplane mode: every flow above still works.
- [ ] Android app info shows no internet permission.
- [ ] Empty library, all-hidden, denied permission, and broken video states are clear.
- [ ] Rotating the device preserves the active item and playback state.

## Offline verification

- Enable airplane mode before launching and repeat the checklist.
- On Android, confirm the release manifest has no `android.permission.INTERNET`:

```bash
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump permissions \
  build/app/outputs/flutter-apk/app-release.apk
```

- On iOS, use Xcode's network inspector or a proxy to confirm zero requests.

## Troubleshooting

- **No media after granting access**: the library may contain only unsupported types,
  or iOS limited access may exclude everything. Choose another source or manage access.
- **Video does not play**: the asset may be iCloud-only or use an unsupported codec. It
  is skipped and marked broken; this is expected offline behavior.
- **Build fails on Android licenses**: run `flutter doctor --android-licenses` and
  accept the SDK licenses.
- **Gradle download stalls**: the first Android build downloads Gradle and Maven
  dependencies; retry on a stable connection. Later builds are cached.

## Data and privacy

- The database is in the app sandbox (`getDatabasesPath()`), with WAL enabled.
- No media is copied into app storage except the platform's temporary playback export.
- No data leaves the device. Uninstalling removes the app database; OS backups may
  include it.

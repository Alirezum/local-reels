# Local Reels — native mobile app

The offline Flutter client for Local Reels. It turns the photos and videos already on
the phone into a full-screen vertical feed. There is no server, account, upload, or
network request; the release Android manifest does not request `INTERNET`.

## What is implemented

- Read-only access to the system media library, a folder, or a single album through
  `photo_manager`. On Android the picker groups flat MediaStore buckets into top-level
  folders whose counts and indexing include every nested subfolder; iOS keeps albums.
- Paged local indexing into a private SQLite database, with missing items marked
  unavailable only after a complete scan.
- Full-screen vertical feed for videos and photos, muted autoplay, tap to pause,
  swipe to advance, and automatic skip of broken media.
- Favorites and hide/restore, both persisted.
- Feed filters: multi-select top-level folders (a selection includes all subfolders)
  and favorites-only. Filters persist across restarts, combine with discovery order,
  and show a dedicated no-matches state with a clear action.
- Weighted discovery (`1 / (1 + views + watchedMinutes / 5)`) and random order,
  with a fresh complete round at the end and no immediate repeat of the last item.
- On-device watch tracking: accrual only while a video is playing, flushes every
  5 seconds and on pause/background/page change, and views derived with a 30-second
  session gap.
- Offline watch dashboard: all-time summary cards, 7/30/90-day activity with
  daily or Monday-based weekly bars, all-time top ten, and a top-level folder
  breakdown including subfolders. Charts are drawn with `CustomPainter`, and every
  chart has data tables and semantic labels.
- Settings for source, filters, dashboard, order, mute, hidden items, and rescan.

The desktop web app, backend, and HTTP API are untouched.

## Requirements

- Flutter stable 3.50+ (Dart 3.14+)
- Android: JDK 17, Android SDK platform 36, build-tools 36.0.0, platform-tools
- iOS: macOS with Xcode 16+, CocoaPods, iOS 15+ simulator or device

## Setup and test

```bash
cd mobile
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

`flutter test` runs the discovery contract vectors, round rules, watch
accrual/flush/session boundaries, SQLite repositories, indexing, feed controller,
folder matching, filter persistence, dashboard aggregation, and dashboard/filter
widget behavior.

## Run on a device

```bash
flutter devices
flutter run -d <device-id>
```

First launch asks for photo/video access, then lets you choose the whole library, an
Android top-level folder (subfolders included), or an iOS album. The feed opens after
the first index batch. Use the filter button in the feed for folder and favorites-only
filters, and the insights button for the watch dashboard.

## Build the APK

```bash
cd mobile
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk ../dist/local-reels-0.2.0.apk
```

The produced APK is `com.localreel.local_reels` version `0.2.0+2`, minSdk 29, target 36.
The Flutter template signs release builds with the debug keystore so the APK can be
sideloaded. For distribution, configure a real release keystore in
`android/app/build.gradle.kts` and never commit the keystore or passwords.

Install:

```bash
adb install -r ../dist/local-reels-0.2.0.apk
sha256sum ../dist/local-reels-0.2.0.apk
# 3f559e934127f20dd921b0c15e9a14e80f76df91cd2b89cb78efe698cd026e8f
```

The first Android build may download Gradle, the Android Gradle Plugin, Kotlin, and
the Flutter NDK. Later builds are cached.

### Network-restricted environments

The Gradle files include Aliyun mirrors before the canonical Google/Maven Central
repositories, and `pubspec.yaml` works with the public pub mirror. If Google Maven is
reachable, the canonical repositories are still used as fallbacks. Flutter artifacts
can be fetched with:

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter
```

## Offline verification

```bash
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump permissions \
  build/app/outputs/flutter-apk/app-release.apk
```

The output must not contain `android.permission.INTERNET`. `ACCESS_NETWORK_STATE` and
`WAKE_LOCK` are contributed by the video playback plugin; they do not grant network
access.

## Known gaps

- No emulator or physical device was available in the build environment, so the
  manual permission/playback/filter/dashboard checklists in
  `specs/003-native-reels-mvp/quickstart.md` and
  `specs/004-mobile-filters-dashboard/quickstart.md` have not been executed here.
- Widget tests for onboarding, playback controls, and the hidden list were not written
  in this pass; their controller/repository behavior is covered by the existing tests.
  The device integration test is not present.
- iOS folder sources are intentionally not offered; the picker keeps albums.
- The APK is debug-signed for sideloading, not Play Store distribution.

## Layout

```text
lib/
  app.dart                     startup, source gate, indexing orchestration
  core/                        clock, IDs, app metadata, folder paths, formatting
  data/db/                     SQLite schema and open
  data/media/                  source adapter, folder grouping, indexer, repository
  data/settings/               settings table (source, order, mute, filters)
  data/watch/                  append-only watch events and repositories
  services/discovery/          weight and round construction
  services/stats/              pure dashboard aggregation
  services/watch/              tracker and session derivation
  features/onboarding/         permission and folder/album picker
  features/feed/               controller, PageView feed, filter sheet, chrome
  features/dashboard/          controller, screen, stat cards and charts
  features/settings/           settings and hidden-items screens
  theme/                       palette and Material theme
test/                          contract, tracker, repository, indexer, controller tests
android/ ios/                  platform shells
```

# Quickstart: Mobile Feed Filters and Watch Dashboard

**Feature**: `004-mobile-filters-dashboard`

## Prerequisites

- Flutter stable 3.50+ (Dart 3.14+)
- Android SDK platform 36, build-tools 36.0.0, JDK 17
- An Android device or emulator with photos and videos in at least two folders
- For iOS: macOS with Xcode 16+ and CocoaPods

## Setup

```bash
cd mobile
flutter pub get
```

If pub or Flutter artifacts are slow, the project also works with:

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter
```

## Automated checks

```bash
cd mobile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

The suite covers:

- folder normalization and recursive matching vectors;
- feed filter persistence, combination, empty matches, and favorite removal;
- folder source serialization and source-option grouping helpers;
- dashboard summary, daily/weekly, top, and folder vectors from
  `contracts/dashboard-stats.md`;
- the existing discovery, watch, repository, indexing, and feed tests.

## Build and install

```bash
cd mobile
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk ../dist/local-reels-0.2.0.apk
adb install -r ../dist/local-reels-0.2.0.apk
```

Verify the package and permissions:

```bash
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump badging \
  build/app/outputs/flutter-apk/app-release.apk | head
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump permissions \
  build/app/outputs/flutter-apk/app-release.apk
```

The permissions output MUST NOT contain `android.permission.INTERNET`.

## Manual verification

Status: **not run in this environment** (no emulator or physical device available).
Run the checklists below on a device before release and record the result here.

### Feed filters

1. Grant media access and choose **All media**.
2. Open the filter sheet from the feed. Confirm every top-level folder is listed with a
   count.
3. Select a folder that has at least one nested subfolder. Confirm the feed contains
   items from both the folder and its subfolders, and nothing outside it.
4. Enable favorites-only. Confirm only favorited items remain and the count updates.
5. Change discovery order. Confirm the filter stays active and only the ordering changes.
6. Force-stop and relaunch. Confirm the folder and favorites filters are restored.
7. Clear filters. Confirm the full feed returns.
8. Hide or unfavorite the active item while favorites-only is on. Confirm it leaves the
   round and the next match appears.

### Folder source (Android)

1. Change the source. Confirm the picker shows top-level folders, not one entry per
   leaf bucket.
2. Pick a parent folder with a nested subfolder. Confirm the item count includes both and
   the feed shows media from both.
3. Rescan. Add a file to the nested subfolder, rescan, and confirm it appears.

### Dashboard

1. Watch a few videos for different lengths, including a pause and a resume after more
   than 30 seconds.
2. Open **Dashboard** from the feed or settings.
3. Confirm total watch time, views, distinct items, and average per view.
4. Switch 7 / 30 / 90 days. Confirm only activity and folder sections change.
5. Switch daily / weekly. Confirm weeks start on Monday and totals match the daily rows.
6. Confirm the top-ten list and folder doughnut match the data tables.
7. Enable airplane mode and repeat. Everything must still load.
8. With no history, confirm the empty states are informative.

## Contract references

- Folder identity and recursive matching: `contracts/feed-filters.md`
- Dashboard math and reference vectors: `contracts/dashboard-stats.md`

## Known gaps

- iOS folder sources are intentionally not offered; the picker keeps albums.
- A physical-device pass is still required for permission dialogs, video playback,
  folder-source rescans, filter persistence across process death, and lifecycle
  flushes; record results here before release.
- The automated suite runs on the host with `sqflite_common_ffi`; Android MediaStore
  bucket grouping is covered by pure helper tests, not by a platform integration test.

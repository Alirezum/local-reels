# Quickstart: Mobile Daily Batch

**Feature**: `005-mobile-daily-batch`

## Build

```bash
cd mobile
/opt/toolchains/flutter/bin/flutter pub get --offline
/opt/toolchains/flutter/bin/flutter test
/opt/toolchains/flutter/bin/flutter analyze --no-pub
/opt/toolchains/flutter/bin/flutter build apk --release
```

Environment used for delivery:

```bash
export ANDROID_HOME=/opt/android-sdk
export ANDROID_SDK_ROOT=/opt/android-sdk
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter
```

Install:

```bash
adb install -r ../dist/local-reels-0.3.0.apk
```

## Automated checks

Status 2026-12-05: `dart format --set-exit-if-changed`, `flutter analyze --no-pub`,
and the full `flutter test` suite pass (139 tests). The release APK was built and
verified; on-device checks below remain pending because no device is available.

- `test/services/batch_selection_test.dart`: size clamping, uniqueness, reproducibility,
  add-exclusion.
- `test/core/dates_test.dart`: local date key formatting and rollover.
- `test/data/batch_repository_test.dart`: round-trip, previous, order preservation,
  malformed/duplicate IDs, created-at stability.
- `test/data/migration_test.dart`: schema 1 data survives upgrade to 2.
- `test/features/batch_controller_test.dart`: setup/choice/feed phases, stable reload,
  continue, add/remove/favorite/hide, empty and error paths.
- `test/features/batch_screen_test.dart`: setup and choice UI, defaults, navigation
  callbacks.

## Manual device checklist

No emulator or physical device is available in this environment; these remain pending.

1. Grant media permission and index a library with nested folders.
2. Open Daily batch from the feed and Settings.
3. Create a batch of 3 from a parent folder; confirm only nested descendants appear.
4. Advance to item 2 and confirm progress and scope.
5. Favorite, hide, remove, and add random; reopen the batch and confirm stored order
   and favorites persist.
6. Force-stop and reopen the app; confirm today's batch is identical.
7. Create a previous-day batch (or manipulate the device date), reopen today, and
   continue it.
8. Remove or hide every item; confirm empty-state actions.
9. Upgrade from the 0.2.0 APK without clearing data; confirm favorites, hidden items,
   and watch history remain.
10. Confirm release APK permissions contain no `android.permission.INTERNET`.

## Verify delivered APK

```bash
sha256sum dist/local-reels-0.3.0.apk
/opt/android-sdk/build-tools/36.0.0/aapt2 dump badging dist/local-reels-0.3.0.apk | head -4
/opt/android-sdk/build-tools/36.0.0/aapt2 dump permissions dist/local-reels-0.3.0.apk
/opt/android-sdk/build-tools/36.0.0/apksigner verify --print-certs dist/local-reels-0.3.0.apk
```

Delivered:

- APK: `dist/local-reels-0.3.0.apk`
- SHA-256: `8cda7b675f7690385d025ab311d530eecf9dcbc1741c4afdbefa0041de13f071`
- Package: `com.localreel.local_reels`, version `0.3.0+3`, minSdk 29, target 36
- Permissions: no `android.permission.INTERNET`
- Signing: Android debug certificate (sideload only)

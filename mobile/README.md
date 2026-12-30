# Local Reels — native mobile app

The offline Flutter client for Local Reels. It turns the photos and videos already on
the phone into a full-screen vertical feed. There is no server, account, upload, or
network request; the release Android manifest does not request `INTERNET`.

## What is implemented

- Read-only access to the system media library, a folder, or a single album through
  `photo_manager`. On Android the picker groups flat MediaStore buckets into top-level
  folders whose counts and indexing include every nested subfolder; iOS keeps albums.
- Local-only media availability fails closed with bounded timeouts. File and thumbnail
  retrieval return empty instead of hanging offline, and thumbnails use an 80-entry,
  32 MiB LRU cache with single-flight request deduplication.
- Paged local indexing into a private SQLite database, with missing items marked
  unavailable only after a complete scan. A complete successful scan clears broken
  flags for one retry; interrupted scans preserve them.
- Full-screen vertical feed for videos and photos, muted autoplay, tap to pause,
  swipe to advance, and automatic skip of broken media. Playback failures are
  attributed to the failing item, deferred until its page is foregrounded, and stale
  video initializations are ignored and disposed.
- Favorites and hide/restore, both persisted. Hidden rows open a full-screen preview
  so an item can be watched before it is restored. Hidden thumbnails load once per
  item/source, and restore disables duplicate taps, keeps the row on failure, and
  shows an error.
- Current/total playback time and a thin progress rail for the active video, in the
  feed, batch, and hidden preview. Tap or drag the rail to seek; a paused video stays
  paused at the new position.
- Compact paused-only captions: the filename and album are hidden while a video plays
  and appear at a smaller scale when it pauses. Photos keep their filename visible.
- Feed filters: multi-select top-level folders (a selection includes all subfolders)
  and favorites-only. Rapid filter taps apply optimistically and persist/reload in
  order; stale loads are discarded. Subfolder wording appears only for folders that
  actually contain nested media. Filters persist across restarts, combine with
  discovery order, and show a dedicated no-matches state with a clear action. Feed
  filters, Daily batch, and Watch dashboard are opened from Settings; the feed chrome
  no longer duplicates those shortcuts.
- Stable daily batch: pick 1-500 random items from the whole library or one top-level
  folder (subfolders included). Today's stored set persists across restarts and a
  previous day can be continued or replaced. The viewer shuffles the set for each
  pass (on open and after the last item) and loops passes indefinitely, like the web;
  it supports favorite, hide, remove, add one random unused item, new set, mute, and
  dashboard access. Write actions are busy-guarded with favorite rollback and visible
  errors, and a screen left open across midnight rolls over to the new day's state.
- Weighted discovery (`1 / (1 + views + watchedMinutes / 5)`) and random order,
  with a fresh complete round after the last slide and no immediate repeat of the
  last item.
- On-device watch tracking: accrual only while a video is playing, flushes every
  5 seconds and on pause/background/page change, and views derived with a 30-second
  session gap.
- Offline watch dashboard: all-time summary cards (watch time, all-time views,
  distinct items, and average view shown once each), 7/30/90-day activity with
  daily or Monday-based weekly bars, all-time top ten, and a top-level folder
  breakdown including subfolders. Refresh failures keep the last good stats visible
  with a retry banner. Charts are drawn with `CustomPainter`, and every chart has data
  tables and semantic labels.
- Settings for source, filters, daily batch, dashboard, order, mute, hidden items,
  and rescan. The Watch section holds Daily batch and Watch dashboard.
- A warm cinema-dark visual system shared across every screen: near-black ground,
  graphite cards, hairline dividers, linen type, amber for active states and
  progress, rose for favorites and destructive actions. Controls keep 44dp targets,
  text scales with the system setting, and reduced-motion preferences are honored.
  Android and iOS launch surfaces use the same `#0C0B0A` canvas, the onboarding
  privacy sheet scrolls at small heights and large text, and feed semantics expose
  playing/paused/unavailable state with a play/pause action for videos while photos
  stay inert. All assets and icons are local; no network-loaded fonts or images.
- Permission changes refresh on app resume without prompting: onboarding and the
  permission gate re-check access, revoked access returns to the gate while keeping
  stored data, and rescans linked to permission refresh are serialized without overlap.
- A custom launcher icon: an amber film reel with six windows and a linen play
  triangle on a near-black ground. The Android set includes legacy, round, and
  adaptive resources; the full iOS app-icon set is generated too. Regenerate with
  `dart run tool/generate_app_icons.dart`.
- A deliberate exit: the first system Back press shows "Press back again to exit"
  and keeps the app open; a second press within two seconds closes it. Pushed
  screens, dialogs, and bottom sheets still close with a single Back.

The desktop web app, backend, and HTTP API are untouched.

## Requirements

- Flutter stable 3.50+ (Dart 3.14+)
- Android: JDK 17, Android SDK platform 36, build-tools 36.0.0, platform-tools
- iOS: macOS with Xcode 16+, CocoaPods, iOS 15+ simulator or device

## Setup and test

```bash
cd mobile
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
```

`flutter test` runs the discovery contract vectors, round rules, watch
accrual/flush/session boundaries, SQLite repositories and schema migration, indexing
and broken recovery, bounded media-source/thumbnail cache behavior, lifecycle
permission/rescan handling, feed/batch controllers and filter ordering, folder
matching, dashboard aggregation, playback progress formatting and semantics,
round/pass advance UI, the two-press exit guard, launcher icon sizes/manifest
references, dark launch surfaces, and dashboard/filter/batch/hidden widget behavior.

## Run on a device

```bash
flutter devices
flutter run -d <device-id>
```

First launch asks for photo/video access, then lets you choose the whole library, an
Android top-level folder (subfolders included), or an iOS album. The feed opens after
the first index batch. Settings owns Feed filters, Daily batch, Watch dashboard, and
Hidden items; the feed itself keeps order, Settings, sound, favorite, and hide.

## Build the APK

```bash
cd mobile
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk ../dist/local-reels-0.8.0.apk
```

The produced APK is `com.localreel.local_reels` version `0.8.0+8`, minSdk 29, target 36.
The Flutter template signs release builds with the debug keystore so the APK can be
sideloaded. For distribution, configure a real release keystore in
`android/app/build.gradle.kts` and never commit the keystore or passwords.

Install:

```bash
adb install -r ../dist/local-reels-0.8.0.apk
sha256sum ../dist/local-reels-0.8.0.apk
# eb696224959124930348d354451262c1f3b057043d16c170163b8d5be06899e0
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

## Storage

The app keeps one private SQLite database. Schema version 2 adds a `daily_batches`
table (`date`, `size`, `folder`, ordered JSON `asset_ids`, `created_at`). Upgrading
from version 1 creates that table in place without touching media, favorites, hidden
state, or watch events. The stored `asset_ids` order is authoritative and is never
rewritten by shuffling; selection is random only at creation, while each viewing pass
is an in-memory shuffled permutation of that stored set.

## Known gaps

- No emulator or physical device was available in the build environment, so the
  manual permission/playback/filter/dashboard/batch checklists in
  `specs/003-native-reels-mvp/quickstart.md`,
  `specs/004-mobile-filters-dashboard/quickstart.md`,
  `specs/005-mobile-daily-batch/quickstart.md`,
  `specs/006-mobile-playback-polish/quickstart.md`,
  `specs/007-mobile-caption-controls/quickstart.md`,
  `specs/008-mobile-icon-exit-guard/quickstart.md`, and
  `specs/009-mobile-audit-remediation/quickstart.md` have not been executed here.
- Widget tests cover the seek math and hit area, paused-only caption visibility, feed
  chrome, settings entry points, hidden preview navigation, the two-press exit guard,
  launcher icon sizes/manifest references, playback semantics, privacy-sheet scrolling,
  and dark launch surfaces. A device integration test for real video seeking, adaptive
  launcher masks, TalkBack behavior, and the hardware Back button is still not present.
- `photo_manager` 3.12.0's iOS retrieval path may internally allow network access for
  iCloud-only assets; Local Reels gates assets locally and bounds retrieval timeouts,
  but real iCloud-only behavior remains a manual device check.
- iOS folder sources are intentionally not offered; the picker keeps albums.
- The batch mirrors the web's daily set but is read-only: move-to-folder is not
  offered because the native app never moves, renames, or deletes user media.
- The APK is debug-signed for sideloading, not Play Store distribution.

## Layout

```text
lib/
  app.dart                     startup, source gate, indexing orchestration
  core/                        clock, IDs, app metadata, dates, folder paths, formatting
  data/db/                     SQLite schema (v2) and open/migration
  data/batch/                  daily batch model and repository
  data/media/                  source adapter, folder grouping, indexer, repository
  data/settings/               settings table (source, order, mute, filters, batch)
  data/watch/                  append-only watch events and repositories
  services/batch/              pure batch selection helpers
  services/discovery/          weight and round construction
  services/playback/           playback progress value and time formatting
  services/stats/              pure dashboard aggregation
  services/watch/              tracker and session derivation
  features/onboarding/         permission and folder/album picker
  features/feed/               controller, PageView feed, filter sheet, chrome
  features/batch/              controller and setup/choice/feed screen
  features/dashboard/          controller, screen, stat cards and charts
  features/settings/           settings and hidden-items screens
  theme/                       palette and Material theme
  widgets/                     shared chrome and the two-press exit guard
tool/                          dependency-free launcher icon generator
test/                          contract, tracker, repository, migration, controller,
                               widget, and icon-asset tests
android/ ios/                  platform shells and generated launcher icons
```

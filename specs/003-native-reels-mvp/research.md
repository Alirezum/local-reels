# Research: Native Offline Reels App

**Feature**: `003-native-reels-mvp` | **Date**: 2026-12-03

This document resolves the technical unknowns in the plan and records why each choice
was made. The user selected Flutter, a native rewrite, and on-device offline operation
before research began.

## D1. Framework: Flutter

**Decision**: Build a new Flutter app in `mobile/` using Dart 3 and the stable channel.

**Rationale**: One codebase covers Android and iOS; the framework's rendering pipeline
is well suited to a full-screen, scroll-snapped media feed; and the plugin ecosystem has
mature system-media and video-playback support. The user explicitly selected Flutter.

**Alternatives considered**:

- **React Native + Expo** — shares TypeScript with the existing frontend but still
  requires a full UI rewrite, and native media-library access needs additional modules.
- **Kotlin + SwiftUI** — best platform integration but two codebases and roughly double
  the implementation and test work for one developer.
- **Capacitor wrapper / PWA** — rejected by the user and by the native-rewrite choice.

## D2. Device media access: `photo_manager`

**Decision**: Use `photo_manager` as the only media-library adapter, exposed through
`MediaSource` and `MediaRepository` interfaces.

**Rationale**: It unifies Android `MediaStore` and iOS `Photos`, including permission
requests, album enumeration, pagination, thumbnails, and asset file access. It supports
Android 13+ granular media permissions and iOS limited-library access. Wrapping it
behind an interface keeps the rest of the app testable with fakes.

**Alternatives considered**:

- **`file_picker` / Android SAF** — Android folders work, but iOS has no equivalent
  user-visible folder, so the two platforms would diverge and the iOS experience would
  still need Photos access.
- **Custom platform channels** — maximum control, but a large amount of Kotlin/Swift
  code to reimplement pagination, permissions, thumbnails, and asset export.
- **Copying media into app storage** — duplicates large files, consumes device storage,
  and conflicts with the read-only containment principle.

**Known limitations**: `AssetEntity.file` may export an asset from Photos to a temporary
file on iOS; this is acceptable for playback but must not be treated as a permanent
copy. iCloud-optimized assets that are not downloaded cannot be played without network,
so they are skipped and reported. Limited access shows only the approved subset.

## D3. Playback: `video_player`

**Decision**: Use the official `video_player` plugin with at most three live
`VideoPlayerController` instances (active, previous, next).

**Rationale**: It delegates to ExoPlayer/AVPlayer, respects platform codecs and audio
focus, and is maintained by the Flutter team. A small controller pool keeps swiping
responsive without the memory cost of one controller per item.

**Alternatives considered**:

- **`media_kit`** — broader codec support and desktop parity, but a heavier native
  dependency and unnecessary for phone-native formats.
- **`better_player` / `chewie`** — add UI or feature surface the MVP does not need.
- **Platform channels to AVPlayer/ExoPlayer directly** — duplicates a solved problem.

**Known limitations**: Decoder support is platform-defined. Files the device cannot
decode are treated as broken, recorded, and skipped. HDR and exotic containers are not
guaranteed; the MVP documents supported types rather than shipping software decoders.

## D4. Local storage: `sqflite`

**Decision**: Store the media index, flags, and watch events in a local SQLite database
opened with `sqflite`.

**Rationale**: The watch-session contract needs ordered events per item and a 30-second
`LAG` comparison; SQL window functions express this directly. `sqflite` is mature, has
no code-generation step, and keeps the dependency surface small. The database lives in
the app sandbox and is included in normal OS backups unless the user disables them.

**Alternatives considered**:

- **`drift`** — type-safe queries and migrations, but adds build_runner and generated
  code for a four-table schema.
- **`isar`** — fast object store, but less transparent SQL for session aggregation and
  a smaller maintenance community.
- **`shared_preferences` only** — unsuitable for event history and aggregate queries.
- **No local store (server)** — rejected because the app must work offline.

## D5. State management: plain `ChangeNotifier`

**Decision**: Use `ChangeNotifier` controllers created in `main.dart` and passed by
constructor. No Riverpod, Bloc, Provider, or service locator.

**Rationale**: The app has one long-lived feed controller, one playback controller, and
one watch tracker. Constructor injection keeps dependencies explicit, makes widget
tests trivial, and avoids a framework whose conventions would dominate a small app.

**Alternatives considered**: Riverpod (powerful but unnecessary), Bloc (ceremony),
Provider (adds a package for one inherited value), global singletons (hard to test).

## D6. Media identity: platform asset ID

**Decision**: Use the platform asset identifier as the primary key
(`AssetEntity.id`), with display name and album path stored as snapshots.

**Rationale**: It is unique across albums, stable for the life of an install, and
available before an asset file is exported. Relative paths are unavailable on iOS and
can change when albums are renamed; content hashes require reading every file, which is
too slow for 10,000 items.

**Trade-offs**: Reinstalling the app, restoring to a new device, or some OS migrations
can change IDs, which breaks continuity with old history. This is documented. The app
never guesses that two items are the same based on filename alone.

## D7. Source model: library or album

**Decision**: The source is the whole system media library or one album. Browse and
selection use the platform picker/album list.

**Rationale**: It is the only model that behaves consistently on both platforms without
special-casing iOS. It also matches how phone users think about photos and videos.

**Alternatives considered**: arbitrary folders (Android-only), multiple simultaneous
sources (scope creep), manual file imports (duplicates media), iCloud/cloud providers
(network, out of scope).

## D8. Feed order: full-library rounds

**Decision**: Build each round by ordering all eligible items once. When the round ends,
build a new round, ensuring the last-shown item is not first.

**Rationale**: Offline operation means there is no server to request more items from.
A full round guarantees every eligible item appears once before repeats and makes the
"end of feed" behavior deterministic. Ordering 10,000 IDs in memory is cheap; the feed
only materializes nearby media.

**Alternatives considered**: endless independent random picks (allows long repeats and
can starve items), precomputed fixed queue (stale after favorites/hides), paginated
server-like windows (adds complexity without benefit at this scale).

## D9. Selection parity and the constitution

**Decision**: Port the existing weight formula and exponential-race ordering to Dart,
publish them as a normative contract with numeric vectors, and amend the constitution
to permit a native adapter under a parity requirement.

**Rationale**: The Python implementation cannot run on a phone. The constitution
requires one shared selection core and forbids reimplementation in an interface layer.
An explicit, tested parity contract is the smallest honest way to satisfy both the
offline requirement and the intent of the rule.

**Alternatives considered**: embedding Python (not viable on iOS/Android), duplicating
without a contract (silent drift), dropping weighted mode on mobile (feature regression),
requiring a server (violates the offline decision).

## D10. Watch tracking: event log with 5-second flushes

**Decision**: Accrue only while playing, flush an event at least every 5 seconds and on
pause/slide change/background/termination, and derive views with a 30-second gap.

**Rationale**: It mirrors the web tracker and backend semantics, survives crashes with
bounded loss, and preserves raw data for any future aggregation. Events are small; even
heavy use stays well within SQLite's capacity.

**Alternatives considered**: a single mutable counter per item (loses session detail and
is vulnerable to crashes), flush-on-exit only (loses too much on force-quit), server
aggregation (unavailable offline).

## D11. Indexing strategy

**Decision**: Fetch assets in pages, upsert them into SQLite in batched transactions,
mark missing assets unavailable after a complete scan, and publish partial results to
the feed after the first batch.

**Rationale**: A 10,000-item library cannot block first paint. Batched writes avoid one
transaction per asset. Marking missing items only after a full scan prevents a partial
scan from hiding most of the library.

**Alternatives considered**: full in-memory index (lost on restart), blocking scan
(poor first-run experience), background isolate talking to plugins (plugin channels are
not isolate-safe without extra plumbing).

## D12. Permissions and platform configuration

**Decision**:

- Android: declare `READ_MEDIA_VIDEO` and `READ_MEDIA_IMAGES` (API 33+), with
  `READ_EXTERNAL_STORAGE` capped at API 32; do **not** declare `INTERNET`.
- iOS: declare `NSPhotoLibraryUsageDescription`; support limited access and the system
  "Manage" flow; declare no network entitlements.

**Rationale**: Least-privilege access, store-review-friendly explanations, and a
manifest-level guarantee that the app cannot phone home.

**Alternatives considered**: broad storage permission (unnecessary and discouraged),
`MANAGE_EXTERNAL_STORAGE` (not appropriate for a media browser), network permission
(contradicts offline-only).

## D13. Testing strategy

**Decision**: Pure Dart tests for selection, watch sessions, and feed rounds; repository
tests against an in-memory/temporary SQLite database; widget tests with fake media and
playback adapters; `integration_test` on an emulator/device for permissions, playback,
and lifecycle; a manual device checklist for platform-only behavior.

**Rationale**: Most correctness lives in pure logic that can be tested quickly. Permissions
and codecs vary by OS version and device, so those paths need real-device validation.

**Alternatives considered**: only manual testing (too slow, regressions), golden
screenshots (brittle across devices), a custom test harness (unnecessary).

## D14. Environment limitation

This workspace has Node and Python but no Java, Android SDK, Gradle, Xcode, or Flutter.
The plan and tasks can be completed here, but `flutter pub get`, builds, and device tests
must run on a development machine with Flutter and the platform toolchains installed.
The repository will document the exact commands in `quickstart.md` and `mobile/README.md`.

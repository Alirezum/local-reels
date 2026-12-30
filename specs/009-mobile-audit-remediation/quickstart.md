# Quickstart: Mobile Audit Remediation

**Feature**: `009-mobile-audit-remediation`

## Prerequisites

```bash
cd mobile
export PATH="/opt/toolchains/flutter/bin:$PATH"
```

The repository is offline. Use `--no-pub` after existing package resolution.

## Automated verification

```bash
cd mobile
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
```

Focused suites by area (examples):

```bash
flutter test --no-pub test/features/reel_page_test.dart
flutter test --no-pub test/data/media_indexer_test.dart
flutter test --no-pub test/data/thumbnail_cache_test.dart
flutter test --no-pub test/data/photo_manager_source_test.dart
flutter test --no-pub test/features/onboarding_screen_test.dart
flutter test --no-pub test/features/feed_controller_test.dart
flutter test --no-pub test/features/feed_filters_test.dart
flutter test --no-pub test/features/filter_sheet_test.dart
flutter test --no-pub test/features/batch_controller_test.dart
flutter test --no-pub test/features/batch_screen_test.dart
flutter test --no-pub test/features/dashboard_screen_test.dart
flutter test --no-pub test/features/hidden_screen_test.dart
flutter test --no-pub test/assets/launch_surface_test.dart
```

## Manual phone checklist (device-only)

1. **iCloud-only asset (iOS)**: Browse a source containing a video/photo that is
   not downloaded locally. Confirm it is treated as unavailable/skipped rather
   than hanging, and no playback waits on a network download. Note that
   `photo_manager` may internally allow iOS network access; this is a residual
   plugin limitation to verify on device.
2. **Permission lifecycle**: Deny media access, open system settings, grant
   access, return to the app. Confirm onboarding/gate update without restart and
   indexing starts. Revoke access while the feed is open and return; confirm the
   permission gate replaces the feed and hidden/favorites/history remain.
3. **Foreground rescan**: With a scan running, background and resume the app;
   confirm the queued rescan starts after the active scan completes and scans do
   not overlap.
4. **Playback failure**: Include a corrupt/undecodable video in a multi-item
   feed; swipe quickly past preloaded pages, then reach the failing item.
   Confirm only that item is skipped with a message naming it and neighbour
   items are untouched. Background the app while an offscreen failure loads and
   confirm no premature skip message.
5. **Semantics/TalkBack**: Confirm photo pages are labelled as photos with no
   play/pause action; video pages announce playing/paused/unavailable state and
   expose a play/pause action.
6. **Gesture/Back**: Confirm hardware/gesture Back behavior and the two-press
   exit guard still work on all screens/modals.
7. **Launch surfaces**: Cold-start in Android light mode and on iOS; confirm no
   white flash and the first surface is near-black `#0C0B0A`.
8. **Large text/small screen**: Open the onboarding privacy sheet at 2x text
   scale and a short viewport; scroll to "Got it" with no overflow.
9. **Hidden restore failure/thumbnail**: If a storage failure can be simulated,
   confirm restore keeps the row and shows an error; confirm scrolling/rebuilding
   hidden rows does not continuously reload thumbnails.
10. **Real seeking/batch rollover**: Confirm video scrubber seeking still works
    and leaving the batch screen open across midnight shows the new day's setup
    or previous-day choice.

# Implementation Plan: Mobile Caption and Playback Controls

**Branch**: `007-mobile-caption-controls` | **Date**: 2026-12-06 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/007-mobile-caption-controls/spec.md`

## Summary

Refine the mobile playback chrome without changing the offline data model:

1. Make the playback rail seekable by sending an ephemeral `Duration?` request to the
   active `ReelPage`, which owns the `VideoPlayerController`.
2. Replace the always-on 30sp filename with a compact title block that is visible only
   while the active video is paused (and for photos).
3. Remove the duplicate Feed filters, Daily batch, and Watch dashboard shortcuts from
   the feed; Settings remains the single navigation surface.
4. Open a hidden item in a full-screen preview from the hidden-items list.

No schema change, no new package, no network permission, and no media writes.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50.1

**Primary Dependencies**: existing `material_ui`, `photo_manager`, `sqflite`,
`video_player`; no new runtime dependency.

**Storage**: unchanged. Seek requests and preview state are in memory only.

**Testing**: `flutter test` with `sqflite_common_ffi`; pure widget tests for the
scrubber seek contract, caption visibility, feed shortcut removal, and hidden preview
navigation.

**Target Platform**: Android 10+ (minSdk 29, target 36); Flutter code remains portable
to iOS.

**Project Type**: Mobile app adapter inside a web/backend monorepo.

**Performance Goals**: A seek is a single `VideoPlayerController.seekTo`; progress
updates stay coalesced to one `ValueNotifier` notification per player tick. The hidden
preview uses the existing thumbnail/video pipeline.

**Constraints**: Offline, no `INTERNET`, read-only media, no web/backend/API changes,
44dp touch targets, 360×640 to 420×900 support, large text, reduced motion.

**Scale/Scope**: One active video per screen; hidden list can contain any number of
items; only one preview at a time.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- Local-first/privacy: PASS. No network, accounts, telemetry, or external calls.
- Filesystem containment: PASS. No media writes; no schema changes.
- Accurate analytics/durability/stable selection: PASS. Seeking changes playback
  position only; watch tracking still accrues while playing and flushes on pause.
- Explicit contracts/shared core: PASS. The seek channel is a typed `Duration?`
  notifier; the caption widget is shared by feed and batch.
- Test-first quality/simplicity: PASS. Widget tests cover seek math, paused-state
  captions, shortcut removal, and hidden preview navigation.
- Native offline adapter: PASS. Release manifest remains without `INTERNET`; media is
  read-only; state stays in private memory or the existing SQLite database.

## Project Structure

### Documentation (this feature)

```text
specs/007-mobile-caption-controls/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── checklists/
│   └── requirements.md
├── contracts/
│   └── ui-controls.md
└── tasks.md
```

### Source Code (repository root)

```text
mobile/lib/
├── core/app_info.dart                          # version 0.6.0 (6)
├── features/feed/
│   ├── feed_screen.dart                        # seek notifier; overlay wiring
│   └── widgets/
│       ├── feed_overlay.dart                   # compact caption; shortcut removal
│       ├── media_caption.dart                  # shared paused-only title block
│       ├── playback_scrubber.dart              # tap/drag seek + 44dp hit area
│       └── reel_page.dart                      # consume seek requests
├── features/batch/
│   └── batch_screen.dart                       # seek notifier; compact caption
└── features/settings/
    ├── hidden_screen.dart                      # tappable rows
    └── hidden_preview_screen.dart              # full-screen viewer
```

### Tests

```text
mobile/test/features/
├── playback_progress_test.dart                 # seek math, hit area, semantics
├── media_caption_test.dart                     # paused-only visibility
├── feed_screen_test.dart                       # shortcuts absent; settings remains
└── hidden_screen_test.dart                     # tap opens preview; back returns
```

## Phase Plan

1. **Setup**: create `007-mobile-caption-controls` Spec Kit artifacts; bump the app
   version to `0.6.0+6`.
2. **Shared caption**: add `MediaTitle` and use it in feed and batch captions; reduce
   the title scale and hide it while playing.
3. **Seek channel**: add `onSeek` to `PlaybackScrubber`, a 44dp gesture surface, and a
   `ValueNotifier<Duration?>` consumed by the active `ReelPage`; wire feed, batch, and
   hidden preview.
4. **Navigation cleanup**: remove the feed filter, batch, and dashboard shortcuts and
   their overlay parameters; keep Settings entry points.
5. **Hidden preview**: add a full-screen route using the existing `ReelPage` and
   scrubber; keep the restore list intact.
6. **Validation**: focused widget tests, full suite, `dart format`, `flutter analyze`,
   release APK, SHA-256, README/Spec updates.

## Complexity Tracking

No constitution violations. The seek channel adds one small notifier per playback
screen, matching the existing `ValueNotifier<PlaybackProgress?>` pattern instead of
introducing a global controller or a new dependency.

# Implementation Plan: Mobile Audit Remediation

**Branch**: `009-mobile-audit-remediation` | **Date**: 2026-12-30 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/009-mobile-audit-remediation/spec.md`

## Summary

Resolve the verified code-level defects from the mobile audit and the selected
low-risk suggestions without changing the product's offline, read-only, or
local-only guarantees. Work is organized into focused commits by risk:

1. Playback failure attribution, stale async video initialization, and deferred
   broken-item reporting.
2. Broken-item recovery on complete rescans.
3. Local availability gating, request timeouts, and a bounded single-flight
   thumbnail cache for the media source.
4. Permission refresh on lifecycle resume for onboarding and the permission gate,
   root-level permission verification, and queued (non-overlapping) rescans.
5. Serialized, version-guarded feed filter mutations and truthful subfolder copy.
6. Guarded batch writes with error rollback, daily rollover, and shared duration
   formatting.
7. Dashboard summary deduplication and refresh-error visibility.
8. Hidden-item restore error handling and stable thumbnail futures.
9. Feed semantics and paused/playing/failed state; scrollable privacy sheet.
10. Dark Android/iOS launch surfaces.

No schema change, no new dependency, no media writes, and no release `INTERNET`
permission. Device-only checks remain manual verification items.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50.1

**Primary Dependencies**: existing `material_ui`, `photo_manager`, `video_player`,
`sqflite`; no new packages.

**Storage**: unchanged SQLite schema version 2 and existing settings keys. A
complete index scan clears `media_items.broken` for the scanned source; an
interrupted scan leaves flags untouched.

**Testing**: `flutter test --no-pub` with `sqflite_common_ffi`, widget tests,
fake clocks, injected/failing repositories and media sources. Static tests parse
Android/iOS launch resources. `flutter analyze --no-pub` and formatting are gates.

**Target Platform**: Android 10+ (minSdk 29, target 36) and iOS 15+.

**Project Type**: Flutter mobile adapter inside a web/backend monorepo; changes
are confined to `mobile/` plus documentation/spec artifacts.

**Performance Goals**: Thumbnail cache capped at 80 entries and 32 MiB with LRU
eviction and in-flight deduplication; no unbounded growth; no extra work on the
playback path.

**Constraints**: Offline-only, read-only media, no release `INTERNET`, dark warm
cinema theme (`#0C0B0A`), 44dp targets, small viewports, large text, reduced
motion, existing actions/copy/keys preserved except explicit fixes.

**Scale/Scope**: About a dozen mobile source files across feed, batch, dashboard,
onboarding, hidden items, media source, and launch resources; focused regression
tests for each behavior.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- Local-first/privacy: PASS. No network, accounts, telemetry, or cloud features
  are added; local availability is checked before media reads and timeouts fail
  closed. Residual `photo_manager` iOS network behavior is documented.
- Filesystem containment: PASS. No schema or media writes; batch/feed writes only
  update existing local SQLite rows/settings.
- Accurate analytics/durability/stable selection: PASS. Watch tracking gains
  failure/visibility stop reporting; batch day rollover preserves stored rows and
  never reshuffles persisted batch order.
- Explicit contracts/shared core: PASS. Shared `formatClock`, repository methods,
  and controller APIs are updated with documented contracts; media identity stays
  the platform asset ID.
- Test-first quality/simplicity: PASS. Every behavior change has regression
  coverage; implementations stay small and reuse existing abstractions.
- Native offline adapter: PASS. Release manifest remains without `INTERNET`; no
  runtime dependencies or public HTTP API changes.

## Project Structure

### Documentation (this feature)

```text
specs/009-mobile-audit-remediation/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── checklists/
│   └── requirements.md
├── contracts/
│   └── remediation.md
└── tasks.md
```

### Source Code (repository root)

```text
mobile/
├── lib/
│   ├── app.dart                                # lifecycle permission check + rescan queue
│   ├── core/format.dart                        # shared clock formatting
│   ├── core/folder_paths.dart                  # nested-folder predicate
│   ├── data/media/
│   │   ├── feed_filter.dart                    # folder option metadata
│   │   ├── folder_sources.dart                 # nested bucket metadata
│   │   ├── media_indexer.dart                  # clear broken on complete scan
│   │   ├── media_repository.dart               # clearBrokenForSource
│   │   ├── photo_manager_source.dart           # local gating, timeouts, cache
│   │   └── thumbnail_cache.dart                # bounded LRU cache
│   ├── features/batch/
│   │   ├── batch_controller.dart               # guarded writes, rollover, versions
│   │   └── batch_screen.dart                   # single listener, actions, formatting
│   ├── features/dashboard/
│   │   ├── dashboard_screen.dart               # unique metrics + error banner
│   │   └── ...
│   ├── features/feed/
│   │   ├── feed_controller.dart                # keyed skip, versioned load, filter queue
│   │   ├── feed_screen.dart                    # keyed error handling, lifecycle
│   │   └── widgets/
│   │       ├── filter_sheet.dart               # conditional subfolder copy
│   │       ├── feed_overlay.dart               # shared clock formatting
│   │       └── reel_page.dart                  # failure/race/semantics fixes
│   ├── features/onboarding/onboarding_screen.dart  # lifecycle refresh + privacy scroll
│   └── features/settings/hidden_screen.dart     # stable thumb future + restore errors
├── android/app/src/main/res/                    # dark launch theme/drawables
├── ios/Runner/Base.lproj/LaunchScreen.storyboard
└── test/                                        # focused regression tests
```

## Phase Plan

1. **Setup**: write Spec Kit artifacts and commit documentation.
2. **Playback safety**: `ReelPage` generation guards, deferred keyed failure
   callback, guarded player operations, accurate semantics; keyed skip APIs in
   Feed/Batch controllers and screens.
3. **Rescan recovery**: clear broken flags only after a complete successful scan.
4. **Media source**: local availability fail-closed, bounded loading timeouts,
   bounded LRU thumbnail cache with single-flight deduplication.
5. **Permissions/lifecycle**: refresh on resume in onboarding/gate, root
   permission verification, queued serialized rescans, remove duplicate FeedScreen
   resume rescan.
6. **Filters**: serialized filter mutations, version-guarded loads, conditional
   subfolder wording.
7. **Batch**: guarded action writes/errors, keyed broken skip, daily rollover,
   single listener, shared clock formatting.
8. **Dashboard/Hidden**: deduplicate summary, visible refresh error, stable hidden
   thumbnail futures and restore error handling.
9. **Accessibility/launch**: feed semantics, scrollable privacy sheet, dark
   Android/iOS launch surfaces.
10. **Validation**: format, analyze, full test suite; update docs/spec validation;
    merge locally to `main` without pushing.

## Complexity Tracking

No constitution violations. New code is limited to a small bounded cache class,
a rescan queue flag in the app root, version counters in existing controllers, and
regression tests. No new architecture or dependencies are introduced.

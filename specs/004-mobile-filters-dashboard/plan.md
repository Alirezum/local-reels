# Implementation Plan: Mobile Feed Filters and Watch Dashboard

**Branch**: `004-mobile-filters-dashboard` | **Date**: 2026-12-03 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/004-mobile-filters-dashboard/spec.md`

## Summary

Add three connected capabilities to the existing offline Flutter client:

1. Feed filters: multi-select top-level folders plus favorites-only, persisted in the
   settings table, applied before discovery rounds are built.
2. Recursive folder sources on Android: the onboarding picker aggregates media-store
   buckets into top-level folders with recursive counts, and the indexer pages across
   every bucket beneath the selected folder. iOS keeps its flat album picker.
3. An offline dashboard: all-time summary cards, 7/30/90-day activity with daily and
   weekly grouping, a top-ten list, and a folder breakdown, all derived from the
   existing `watch_events` table.

No table migration is required: filter preferences are new settings keys, and dashboard
values are derived from existing rows. Charts are drawn with Flutter `CustomPainter`
widgets, so no package is added.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50.1

**Primary Dependencies**: `photo_manager` 3.12, `sqflite` 2.4, `video_player` 2.14,
`material_ui` 1.12. No new runtime dependency.

**Storage**: On-device SQLite (`media_items`, `watch_events`, `settings`). Schema stays
at version 1; new settings keys are `feed.folders` and `feed.favorites_only`.

**Testing**: `flutter_test` with `sqflite_common_ffi`; pure unit tests for folder
normalization, filtering, and dashboard aggregation; controller tests; widget tests for
the filter sheet and dashboard sections where practical.

**Target Platform**: Android 10+ (minSdk 29) and iOS 15+; Android is the primary APK
target for this pass.

**Project Type**: Mobile app inside the existing monorepo (`mobile/`), with the web app,
backend, and HTTP API untouched.

**Performance Goals**: Filter changes rebuild a round from already-loaded eligible rows
without a database rescan; dashboard aggregation over 100k watch events should complete
in under 300 ms on a mid-range phone; folder source indexing keeps the existing 200-item
page size.

**Constraints**: Fully offline, no `INTERNET` permission, read-only media access, no
schema migration, no new package, portrait orientation, existing 30-second view and
5-second flush contracts unchanged.

**Scale/Scope**: Personal libraries up to roughly 20k items and several years of watch
events; dashboard shows at most 90 daily buckets and 10 top items.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
|-----------|------|--------|
| I. Local-First and Private by Default | All aggregation is local; no network, account, or telemetry; no new permission | PASS |
| II. Filesystem and Data Containment | Read-only media; state stays in the app sandbox; no file moves or deletes | PASS |
| III. Accurate Analytics, Data Durability, and Stable Selection | Reuses the 30-second session gap and append-only events; dashboard is derived, never a mutable counter; discovery weights unchanged | PASS |
| IV. Explicit API Contracts and Shared Core | New local contracts define folder identity and dashboard aggregation; the HTTP API is unchanged | PASS |
| V. Test-First Quality and Simplicity | Pure helpers are tested first; no new dependency; charts use built-in painting | PASS |
| Frontend design clause | Dashboard and filter sheet reuse the near-black canvas, restrained chrome, and purple-pink-gold accents | PASS |

**Gate result**: PASS. The feature extends the existing native offline adapter under the
same parity contracts; no constitutional amendment is needed.

## Project Structure

### Documentation (this feature)

```text
specs/004-mobile-filters-dashboard/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── feed-filters.md
│   └── dashboard-stats.md
├── checklists/
│   └── requirements.md
└── tasks.md
```

### Source Code (repository root)

```text
mobile/lib/
├── core/
│   ├── app_info.dart                 # version bump to 0.2.0+2
│   ├── format.dart                   # watch-duration formatting
│   └── folder_paths.dart             # top-level folder identity and labels
├── data/
│   ├── media/
│   │   ├── media_source.dart         # add SourceKind.folder
│   │   ├── media_repository.dart     # allItems() for dashboard names
│   │   └── photo_manager_source.dart # folder options + virtual paging
│   ├── settings/settings_store.dart  # folder + favorites persistence
│   └── watch/watch_repository.dart   # allEvents() ordered for aggregation
├── services/
│   ├── discovery/selection.dart      # unchanged
│   └── stats/dashboard_stats.dart    # pure aggregation
├── features/
│   ├── feed/
│   │   ├── feed_controller.dart      # filters, counts, empty-match state
│   │   ├── feed_screen.dart          # filter sheet entry and empty state
│   │   └── widgets/
│   │       ├── feed_overlay.dart     # filter button and active chip
│   │       └── filter_sheet.dart     # folder + favorites controls
│   ├── dashboard/
│   │   ├── dashboard_controller.dart
│   │   ├── dashboard_screen.dart
│   │   └── widgets/
│   │       ├── activity_chart.dart
│   │       ├── folder_chart.dart
│   │       └── stat_card.dart
│   ├── onboarding/onboarding_screen.dart # folder/album labels
│   └── settings/settings_screen.dart     # filter and dashboard entries
└── app.dart                          # load filters, pass dependencies

mobile/test/
├── core/folder_paths_test.dart
├── services/dashboard_stats_test.dart
├── features/feed_filters_test.dart
├── features/dashboard_controller_test.dart
└── data/repositories_test.dart       # extended settings/source coverage
```

## Phase 0: Research Summary

See [research.md](./research.md). Key decisions:

- Folder identity is the first non-empty segment of `albumPath`, matching the web app's
  `top_folder` rule; selecting it matches the folder itself and every `folder/…`
  descendant.
- Android folder options come from `AssetPathEntity.relativePathAsync`; counts are
  summed per top-level folder. Indexing a folder pages across all matching buckets with
  `getAssetListRange`.
- iOS keeps albums because `PHAssetCollection` has no filesystem path.
- Filtering happens in Dart on the eligible list, keeping the discovery contract and
  tests independent of SQL.
- Dashboard aggregation is a pure function over events and media rows, so timezone and
  session rules are testable without a database.
- Charts are custom painted; no chart package is added.

## Phase 1: Data Model and Contracts

See [data-model.md](./data-model.md) and the two contracts. No SQL migration is needed.

- `MediaSource` gains `SourceKind.folder`; settings round-trip includes it.
- `FeedFilter` is `{Set<String> folders, bool favoritesOnly}`.
- `DashboardStats` contains `summary`, `daily`, `weekly`, `top`, and `folders`.
- `DailyActivity` carries a local `DateTime` day key, watched milliseconds, and views.
- `FolderActivity` uses the same normalized top-level folder key as the feed filter.

## Implementation Approach

### Folder identity

`folder_paths.dart` normalizes backslashes, trims, collapses duplicate slashes, and
returns the first segment or `(root)` when empty. `folderMatches(path, folder)` is true
for an exact match and for any descendant. Both the filter and dashboard use this helper
so counts cannot drift.

### Folder sources

`PhotoManagerSource` resolves a source once per index run and caches the matching
`AssetPathEntity` list plus counts:

- library: the `isAll` path;
- album: the path with the stored ID;
- folder: every non-all path whose `relativePathAsync` top segment equals the source ID.

`page()` walks the cached paths in order and translates the virtual page offset into
`getAssetListRange` calls, so the indexer and its 200-item batches stay unchanged.
`invalidate()` clears the cache before each rescan. On iOS, `sources()` returns albums;
folder sources are never offered.

### Feed filters

`FeedController` keeps the full eligible list and the current filter. `load()` applies
favorites then folders before building the round. Folder counts come from the unfiltered
eligible list. Filter changes persist first, then reload while preserving the current
item when it still matches. A separate `filteredEmpty` flag drives the dedicated empty
state.

### Dashboard

`WatchRepository.allEvents()` returns events ordered by asset, recorded time, and ID.
`MediaRepository.allItems()` returns every media row, including unavailable ones, so
history keeps a display name. `buildDashboardStats` walks each asset once, marks session
starts with the 30-second gap, and accumulates summary, daily, folder, and top totals in
a single pass. The controller exposes `rangeDays` (7/30/90) and `grouping` (daily/weekly)
and reloads on range changes.

The dashboard screen uses the existing theme: summary cards, a bar-style activity chart,
a top-ten list with proportional bars, and a doughnut folder chart with a legend. Each
chart has a text/table equivalent and semantic labels.

## Testing Strategy

- Folder helper vectors: trailing slashes, nested paths, case, root, duplicate slashes.
- Filter controller: recursive matching, favorites combination, persistence, empty
  match, current-item preservation, favorite removal under favorites-only.
- Dashboard aggregator: session boundaries at 29,999/30,000 ms, day boundaries, Monday
  weeks, zero-fill, range filtering, removed media names, top ordering, folder sums.
- Settings round-trip for folder sets and favorites-only.
- Source serialization for `SourceKind.folder`.
- Widget tests for the filter sheet and dashboard empty/loaded states where the test
  harness allows; otherwise controller coverage is mandatory.

## Risks and Mitigations

| Risk | Mitigation |
|------|------------|
| Android folder aggregation double-counts assets that appear in multiple buckets | Media-store buckets are disjoint; aggregate by bucket ID and assert the sum in tests |
| Virtual paging skips items when an asset disappears mid-scan | Page by returned length and tolerate short ranges; a rescan repairs the index |
| Dashboard aggregation is slow on very large histories | Single pass, indexed queries by `recorded_at`, no per-asset N+1 queries |
| Local-time grouping differs from the web's UTC dates | Contract explicitly defines local calendar days; tests pin a fixed timezone where possible |
| Filter changes interrupt playback | Preserve the current item when it still matches; otherwise jump once after the rebuild |

## Post-Design Constitution Re-Check

- Local-first: PASS — no network, permissions, or external services added.
- Containment: PASS — read-only media and app-private state only.
- Analytics/selection: PASS — events stay append-only; 30-second sessions and 5-second
  flushes unchanged; weights unchanged.
- Contracts: PASS — folder and dashboard contracts are documented and tested.
- Simplicity: PASS — no new package or schema; pure helpers and built-in painting.

**Gate result**: PASS. Ready for task generation.

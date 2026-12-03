# Data Model: Mobile Feed Filters and Watch Dashboard

**Feature**: `004-mobile-filters-dashboard` | **Date**: 2026-12-03

## Persistent Data

No table is added or altered. The schema stays at version 1.

### `media_items` (existing)

| Column | Use in this feature |
|--------|---------------------|
| `asset_id` | Join key for watch history and dashboard names |
| `source_id` | Active source scope |
| `display_name` | Feed subtitle, top-ten list |
| `album_path` | Folder identity for filters and dashboard |
| `favorite` | Favorites-only filter |
| `hidden`, `broken`, `available` | Existing eligibility rules |
| `modified_at`, `last_seen_at` | Existing rescan behavior |

Folder identity is derived, never stored: `folderOf(albumPath)` returns the first
non-empty path segment after normalizing `\` to `/`, trimming, and collapsing duplicate
slashes; an empty path returns `(root)`.

### `watch_events` (existing)

| Column | Use in this feature |
|--------|---------------------|
| `asset_id` | Grouping for sessions, top list, folder rollup |
| `recorded_at` | Day attribution and 30-second session gap |
| `watched_ms` | Watch-time totals |
| `started_at`, `ended_at` | Kept for diagnostics; not used by dashboard math |

Events remain append-only. Dashboard values are always derived.

### `settings` (existing)

| Key | Type | Meaning |
|-----|------|---------|
| `feed.folders` | JSON array of strings | Selected top-level folder keys; empty means all |
| `feed.favorites_only` | `'0'` / `'1'` | Favorites-only feed filter |
| `source.kind` | `library` / `album` / `folder` | Extended enum |
| `source.platform_id` | string | Folder prefix for folder sources |
| `source.display_name` | string | Picker label |
| `source.permission_scope` | `full` / `limited` / `denied` | Existing |
| `source.last_indexed_at` | epoch ms | Existing |

Defaults: `feed.folders = []`, `feed.favorites_only = false`. Unknown folder keys are
dropped on load when they no longer exist in the eligible set.

## Runtime Models

### `MediaSource` (extended)

```text
MediaSource
  kind: library | album | folder
  platformId: string        // all, album id, or top-level folder key
  displayName: string
  permissionScope: full | limited | denied
  lastIndexedAt: int
```

Rules:
- `library`: `platformId == 'all'`, indexes the all-media path.
- `album`: `platformId` is an `AssetPathEntity.id`; iOS default.
- `folder`: `platformId` is a top-level folder key; Android only.
- Serialization round-trips all three kinds; unknown kinds fall back to `library` for
  forward compatibility.

### `FeedFilter`

```text
FeedFilter
  folders: Set<String>      // empty = all folders
  favoritesOnly: bool

  isActive: folders.isNotEmpty || favoritesOnly
  matches(item): (folders.isEmpty || folderOf(item.albumPath) in folders)
                 && (!favoritesOnly || item.favorite)
```

Filtering order: availability/hidden/broken from the repository, then favorites, then
folders. The round builder sees only matching items.

### `FolderOption`

```text
FolderOption
  name: string
  count: int
  selected: bool
```

Counts come from the unfiltered eligible list. Sorted by name, with `(root)` last.

### `DashboardStats`

```text
DashboardStats
  summary: DashboardSummary
  daily: List<DailyActivity>       // length == rangeDays, oldest first
  weekly: List<DailyActivity>      // Monday-start groups
  top: List<TopWatchedItem>        // at most 10, all-time
  folders: List<FolderActivity>    // selected range, descending watch time

DashboardSummary
  totalWatchedMs: int
  totalViews: int
  distinctItems: int
  averageMsPerView: double

DailyActivity
  day: DateTime (local date-only)
  watchedMs: int
  views: int

TopWatchedItem
  assetId: string
  displayName: string
  watchedMs: int
  views: int

FolderActivity
  folder: string
  watchedMs: int
  views: int
```

### Session derivation

For each asset, sort events by `recorded_at` then `id`. The first event with
`watched_ms > 0` starts a view; each later event starts a new view when
`recorded_at - previous_recorded_at >= 30_000`. `views` counts those starts. Events with
`watched_ms == 0` are ignored. This matches `deriveWatchStats` and the backend CTE.

### Range rules

- `rangeDays` is 7, 30, or 90.
- `startDay = localDate(now) - (rangeDays - 1) days`.
- An event belongs to the range when its local day is between `startDay` and
  `localDate(now)`, inclusive.
- Daily rows are zero-filled for every day in the range.
- Weekly rows group daily rows by the Monday on or before each day; a partial first or
  last week is kept as-is.
- Summary, top list, and session-start flags use all events, not just the range.
- Folder rows include only events in the range; folder names use the same `folderOf`
  helper as the feed.
- All durations are integer milliseconds internally; the UI formats them.

## State Transitions

```text
Feed filter change
  persist settings -> rebuild eligible view -> preserve current if it matches
  -> if no match: filteredEmpty = true, show clear action
  -> if match: build new round, reset index to 0

Favorites-only + unfavorite active
  update row -> remove active from round -> next item becomes active
  -> if empty: filteredEmpty = true

Folder source selected
  save source -> invalidate source cache -> index matching buckets
  -> publish first batch -> build feed

Dashboard range/grouping change
  reload controller -> aggregate from stored events -> repaint charts
```

## Invariants

- No item outside the active filter is ever inserted into a round.
- Folder counts and folder slices use the same normalization; `DCIM/` and `DCIM` are one
  folder.
- Selecting every folder is equivalent to selecting none.
- Watch events are never mutated or deleted by this feature.
- Dashboard totals are recomputed from events on every load; no counter is persisted.

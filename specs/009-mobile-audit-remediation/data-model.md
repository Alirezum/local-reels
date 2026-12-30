# Data Model: Mobile Audit Remediation

**Feature**: `009-mobile-audit-remediation`

This feature adds no database tables, columns, settings keys, or migrations.
It adds ephemeral controller/cache state and tightens behavior around existing
rows.

## Existing persistent rows touched

### `media_items`

| Column | Use in this feature |
| --- | --- |
| `asset_id` | Stable key for keyed broken skip, favorites, hidden restore, thumbnails. |
| `source_id` | Scope for clearing `broken` after a complete index scan. |
| `modified_at` | Existing rule: a changed modification time clears `broken` during upsert. |
| `broken` / `last_error` | Set on load failure; cleared by modification-time change or completed scan of that source; untouched by interrupted scans. |
| `hidden` | Batch/feed hide and hidden-screen restore; failures leave value unchanged. |
| `favorite` | Batch/feed favorite toggle; optimistic UI reverted on write error in batch. |
| `available` | Existing complete-scan availability handling unchanged. |

### `settings`

Existing keys only: `source.permission_scope` and `source.last_indexed_at` are
updated after permission verification/rescan; `feed.folders`,
`feed.favorites_only`, `feed.order`, `player.muted`, `batch.size`,
`batch.folder` keep their existing formats.

## Ephemeral state

### `ReelPage` state

| Field | Type | Description |
| --- | --- | --- |
| `initToken` | `int` | Incremented per item change/init/dispose; stale async completions exit/dispose. |
| `failed` | `bool` | Current page could not load/play. |
| `failedItem` | `MediaItem?` | Item identity captured at failure time. |
| `failureReported` | `bool` | `onError`/stop reporting occurred at most once. |
| `loadingVideo` | `bool` | Video initialization in progress. |
| `userPaused` | `bool` | Explicit user pause; distinct from lifecycle pause. |

Failure reporting transition:

```text
loading --failure(active && appActive)--> failed + reported
loading --failure(inactive)--> failed + pending
pending --becomes active && appActive--> failed + reported (once)
reported --retry? no; page is skipped-->
```

### `ThumbnailCache`

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `maxEntries` | `int` | 80 | Maximum cached thumbnails. |
| `maxBytes` | `int` | 33,554,432 (32 MiB) | Maximum total cached byte size. |
| `_entries` | `LinkedHashMap<String, Uint8List>` | — | LRU order: least recent first, hits re-insert at newest. |
| `_totalBytes` | `int` | 0 | Sum of cached byte lengths; invariant matches entries. |

Keys are `assetId:width:height`. `put` ignores entries larger than `maxBytes`,
replaces existing values, evicts from the front until both bounds hold. A cache
generation in `PhotoManagerSource` prevents loads started before `invalidate()`
from populating stale entries; the in-flight map deduplicates concurrent loads
and is cleared on invalidation.

### `FeedController`

| Field | Type | Description |
| --- | --- | --- |
| `_loadVersion` | `int` | Incremented at each load/filter change; stale completions exit without notifying. |
| `_filterChain` | `Future<void>` | Serializes filter persistence and reload work in tap order. |
| `_nestedFolders` | `Set<String>` | Top-level folders having at least one nested album path. |

### `BatchController`

| Field | Type | Description |
| --- | --- | --- |
| `_loadVersion` | `int` | Guards overlapping loads/day-rollover reloads. |
| `_busy` | `bool` | Serializes batch writes (favorite/hide/broken/add/remove/create/continue). |
| `_actionError` | `String?` | Visible write failure; cleared on next action/clear. |
| `_today` | `String` | Existing local `YYYY-MM-DD` key; compared against clock in `checkDayRollover()`. |

### App root lifecycle state

| Field | Type | Description |
| --- | --- | --- |
| `_scanInFlight` | `bool` | One index scan runs at a time. |
| `_queuedRescan` | `MediaSource?` | Latest source requested while a scan runs; started after the active scan. |
| `_permissionCheckVersion` | `int` | Discards stale permission query results after source changes/resumes. |

### Dashboard controller

Existing `_stats`, `_error`, `_loading`, `_loadVersion`: stats are retained on
a failed refresh while `_error` drives a visible banner and retry; initial error
with no stats keeps the existing full error panel.

### Hidden screen

Per-item `_restoring` set guards duplicate restore taps; a failed restore leaves
the row and clears the busy flag with an error SnackBar. `_Thumb` stores its
`Future<Uint8List?>` in state and refreshes only when item/source changes.

## Android/iOS launch resources

- Android: `values/colors.xml` defines `launch_background` `#0C0B0A`;
  `drawable`/`drawable-v21/launch_background.xml` reference it; both
  `values/styles.xml` and `values-night/styles.xml` use a dark parent and the
  same launch/normal window background.
- iOS: `LaunchScreen.storyboard` background RGB `(12/255, 11/255, 10/255)`.

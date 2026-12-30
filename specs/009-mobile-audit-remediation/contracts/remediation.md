# Contract: Mobile Audit Remediation

**Feature**: `009-mobile-audit-remediation` | **Status**: Normative

This contract extends the existing mobile playback, media-source, filter, batch,
and dashboard contracts. Existing contracts remain authoritative unless refined
here.

## 1. Reel failure and page lifecycle

- `onError(item)` MUST be called with the item passed to the failing `ReelPage`,
  at most once per page instance.
- If the page is inactive (offscreen or round gate) or `appActive` is false at
  failure time, reporting MUST wait until the page becomes active and the app is
  foregrounded. Reporting also stops any playing callback for that item.
- Async video initialization MUST be token-guarded by item identity/disposal.
  A stale completion MUST dispose its `VideoPlayerController` and MUST NOT call
  `setState`, report playback, or fail the new item.
- Player commands (`initialize`, `setLooping`, `setVolume`, `play`, `pause`,
  `seekTo`) MUST catch platform errors; a current-item error becomes a page
  failure, never an uncaught async exception.
- A failed page shows the existing offline failure copy and semantic failure
  state. It does not report playing.

## 2. Keyed broken skip

```dart
FeedController.markBrokenAndSkip([String? assetId])
BatchController.markBrokenAndSkip([String? assetId])
```

- No argument preserves the existing "current item" behavior used by existing
  tests/callers.
- With an `assetId`, ONLY that item's row is marked broken and ONLY that item is
  removed from the visible list. Screens MUST pass the failing item's `assetId`.
- Feed skip removes the row from the current round without changing other items;
  index adjusts like hide. Batch skip is guarded by `_busy`; on persistence error
  it sets `actionError` and leaves the visible list unchanged.

## 3. Broken recovery

- `MediaRepository.clearBrokenForSource(String sourceId)` sets `broken = 0` and
  `last_error = NULL` for rows in that source.
- `MediaIndexer.index` calls it only after every page and
  `markMissingUnavailable` complete successfully.
- A scan that throws/fails before completion MUST NOT clear broken flags.
- Existing `modified_at` change recovery in `upsertAll` is preserved.

## 4. Media source local-only and thumbnails

- Local availability check has a bounded timeout (default 4s). Timeout, error,
  null asset, or `false` result means unavailable.
- `fileFor(assetId)` returns `null` without attempting file retrieval when the
  asset is unavailable; file retrieval is bounded (default 20s) and returns
  `null` on error/timeout.
- `thumbnailFor(assetId, width, height)` returns `null` without attempting
  thumbnail retrieval when unavailable; thumbnail retrieval is bounded (default
  15s) and returns `null` on error/timeout.
- Thumbnail caching defaults: max 80 entries and 32 MiB. Keys are
  `assetId:width:height`. Hits refresh recency. Least-recently-used entries are
  evicted until both bounds hold. A single image exceeding the byte budget is
  returned to the caller but not cached. Concurrent requests for the same key
  share one loader invocation. `invalidate()` clears path/count caches, cached
  thumbnails, and in-flight entries, and prevents pre-invalidation loads from
  re-caching results.

## 5. Permissions and rescans

- `OnboardingScreen` and `PermissionGateScreen` observe `resumed` and query
  `currentPermission()` without prompting. Onboarding updates its permission
  state and loads/refreshes albums when access is granted; the gate calls
  `onGranted(scope)` when access is no longer denied.
- On resume with a configured source, the app root queries current permission.
  Denied shows the gate while keeping existing rows/history/flags. Non-denied
  updates/saves `source.permission_scope` and requests a rescan.
- Rescans never overlap. A rescan requested while one is running is queued; the
  latest queued request runs after the active scan finishes.
- `FeedScreen` lifecycle only updates playback foreground state; it MUST NOT
  call `onRescan` on resume.

## 6. Feed filters and loads

- Filter mutations (`toggleFolder`, `setFavoritesOnly`, `clearFilters`) update
  optimistic UI state in tap order, serialize persistence/reload through a
  queue, and never leave an unhandled async error.
- `FeedController.load` is version-guarded: only the newest load may publish
  items, folder metadata, round ID, loading, or error state. Stale results and
  stale errors are ignored.
- `FolderOption.includesSubfolders` is true only when at least one eligible
  item in that top-level folder has a path with nested segments. Root and flat
  folders are false. `FilterSheet` appends `· includes subfolders` only when
  true.
- Onboarding folder rows use the same nested-folder distinction for Android
  folder groups.

## 7. Batch and dashboard

- Batch favorite/hide/broken actions check `_busy` and catch persistence errors.
  Favorite rollback restores the prior favorite value; hide/broken do not remove
  items on failure. Errors appear in `actionError`; busy clears in `finally`.
- `checkDayRollover()` compares `localDateKey(clock.now())` with `_today` and
  reloads when changed (unless busy). `BatchScreen` calls it on resume and from
  its existing timer so a visible screen rolls over at midnight.
- `BatchScreen` uses one listener mechanism (the manual `_onControllerChanged`
  with `setState`); no duplicate `ListenableBuilder`.
- Feed and batch duration labels use `formatClock` (`m:ss`, `h:mm:ss` at >= 1h).
- Dashboard summary shows watch time, total views, distinct items, and average
  view exactly once. On refresh failure with existing stats, the last good stats
  remain and an error message with retry is visible.

## 8. Hidden items and accessibility/launch

- Hidden thumbnails request once per item/source across parent rebuilds; errors
  show the placeholder icon.
- Restore disables duplicate taps while writing; failure keeps the row, shows an
  error SnackBar, and re-enables restore.
- Feed semantics: photos expose `Photo <name>` and no tap action; videos expose
  `Video <name>, playing` / `paused` / `unavailable offline` plus a button/tap
  action with a play/pause hint.
- Privacy sheet is scrollable within a bounded height and overflow-free at
  small heights and 2x text scale.
- Android and iOS launch backgrounds use `#0C0B0A` in light and dark modes.
- Release manifest remains without `android.permission.INTERNET`; no new
  dependency, schema, or web/backend/API change.

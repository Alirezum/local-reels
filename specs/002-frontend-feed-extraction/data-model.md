# Phase 1 Data Model: Frontend Feed Extraction

**Feature**: `002-frontend-feed-extraction`
**Date**: 2026-11-05

This feature introduces no persisted data, database schema, or API payload changes. The
model below describes the in-memory frontend state that moves into the shared
composable.

## FeedSession

The shared state and lifecycle for one mounted feed view.

| Field | Type | Description |
|-------|------|-------------|
| `feedEl` | Vue ref of HTMLElement \| null | Scroll-snap feed container; used by the observer and scroll helpers |
| `reelComps` | Vue ref of component[] | Rendered `ReelItem` component instances, indexed by slide |
| `videos` | Vue ref of Video[] | Ordered feed slides, each with a unique `queueKey` |
| `activeIndex` | Vue ref of number | Index of the currently visible slide |
| `loading` | Vue ref of boolean | True while the initial load is in progress |
| `loadError` | Vue ref of string | Initial-load error message |
| `brokenIds` | Set of string | Video IDs that failed to load and must be skipped |
| `activeVideo` | computed Video \| null | `videos[activeIndex]`, or null |
| `nextQueueKey` | number (private) | Monotonic key source for `v-for` identity |
| `appending` | boolean (private) | Re-entrancy guard for append operations |
| `starting` | boolean (private) | Suppresses the threshold watcher while a new feed is starting |

### Invariants

- Every item in `videos` has a unique `queueKey`.
- `activeIndex` is always within `[0, max(videos.length - 1, 0)]`.
- `brokenIds` contains only IDs that failed in the current mount or were blocked.
- `loadError` is non-empty only when the initial load failed.
- `activeVideo` is null when the feed is empty.

### Transitions

| Event | Transition |
|-------|------------|
| Initial load | `reset(items)` clears state, assigns queue keys, sets `activeIndex = 0` |
| Scroll/observer change | `onObserverIndex(index)` updates `activeIndex` and watch-tracker state |
| Near end | `maybeAppend()` calls `fetchMore(context)`, appends queued items, trims if needed, compensates scroll, rebinds observer |
| Reel state event | `onReelState({ index, playing })` updates the watch tracker when the index is active |
| Reel error | `onReelError(video)` adds the ID to `brokenIds` |
| Remove/block | `removeVideo(id)` filters the list, clamps `activeIndex`, rebinds, scrolls to the active slide |
| Move | `replaceVideo(oldId, updated)` updates the matching item in place |
| Reset | `reset(items)` disconnects the observer, clears tracker state, replaces the feed |
| Dispose | The view sets its disposal flag; the composable stops appending and the observer disconnects |

## AppendStrategy

The view-supplied data source for the next slides.

| Field | Type | Description |
|-------|------|-------------|
| `fetchMore` | `(context: { videos: Video[], activeIndex: number }) => Promise<Video[]> \| Video[]` | Returns the next slides. An empty array means "nothing to append". |
| `ahead` | number (default 8) | Trigger append when fewer than this many slides remain after the active one |
| `maxTotal` | number (default Infinity) | Stop appending once the feed exceeds this size; do not trim |
| `maxSlides` | number (default Infinity) | Trim the oldest slides after append until this size remains |
| `onTrim` | `(excess: number, feedEl) => void` (optional) | Called after trim and `nextTick`; batch uses it to compensate scroll |
| `enabled` | `() => boolean` (optional) | View-specific gate (for example, batch phase must be `feed`) |
| `isDisposed` | `() => boolean` | View-provided disposal check |
| `appendWhileLoading` | boolean (optional) | Batch preloads during its initial load; Reels waits until loading ends |

### Strategy implementations

| View | `fetchMore` | `maxTotal` | `maxSlides` | `onTrim` | `enabled` |
|------|-------------|------------|-------------|----------|-----------|
| `ReelsView` | API random batch with filters, filtered against recent/broken IDs | 1900 | Infinity | none | always true |
| `BatchView` | Shuffled round from `batch.videos` | Infinity | 120 | `feed.scrollTop -= excess * feed.clientHeight` | `phase === 'feed'` |

## ViewAdapter

The view-specific state and actions that remain outside the composable.

| View | Retained responsibilities |
|------|---------------------------|
| `ReelsView` | `order`, `activeFolders`, `favoritesOnly`, folder persistence, config load, folder/order menus, `onBlock`, `moveActiveTo`, `onKeydown` order-toggle |
| `BatchView` | `phase`, `batch`, `previous`, `newSize`, `newFolder`, `busy`, `actionError`, batch create/continue/add/remove/replace, `onBlock`, `moveActiveTo`, batch phase rendering |

## Persisted State

No schema changes. Existing browser keys remain:

- `lr.order` — feed order mode
- `lr.folders` — selected folder filters
- `lr.batchSize` — last batch size
- `lr.batchFolder` — last batch folder
- `lr.muted` — mute preference (owned by `useMediaControls`)

## API Contracts

No changes. Both views continue to use the existing `frontend/src/api.js` functions.

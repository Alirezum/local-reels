# Contract: Feed Session Composable

**Feature**: `002-frontend-feed-extraction`
**Module**: `frontend/src/composables/useFeedSession.js`
**Pure helpers**: `frontend/src/utils/feed.js`

This contract defines the boundary between the shared feed session and the two view
adapters. It is internal to the frontend; no HTTP API changes.

## `useFeedSession(options)`

```js
const session = useFeedSession({
  fetchMore,        // required
  ahead = 8,
  maxTotal = Infinity,
  maxSlides = Infinity,
  onTrim = null,
  enabled = () => true,
  isDisposed = () => false,
  initialLoading = true,
})
```

### Inputs

| Input | Type | Required | Default | Contract |
|-------|------|----------|---------|----------|
| `fetchMore` | `(context) => Promise<Video[]> \| Video[]` | yes | — | Returns the next slides. Must not mutate `videos`. An empty array is valid. |
| `ahead` | number | no | 8 | Append when `videos.length - activeIndex - 1 <= ahead`. |
| `maxTotal` | number | no | Infinity | If `videos.length > maxTotal`, skip appending. Does not trim. |
| `maxSlides` | number | no | Infinity | After append, remove oldest slides until `videos.length <= maxSlides`. |
| `onTrim` | `(excess, feedEl) => void` | no | null | Called after trim and `nextTick`. `excess` is the number of removed slides. |
| `enabled` | `() => boolean` | no | `() => true` | If false, append is skipped. Used by batch phases. |
| `isDisposed` | `() => boolean` | no | `() => false` | If true, no append, rebind, or state update occurs. |
| `initialLoading` | boolean | no | true | Initial value of `loading`. |
| `appendWhileLoading` | boolean | no | false | Allow appends while `loading` is true. Batch uses this to preload during its initial load, matching the pre-refactor behavior. |

`context` passed to `fetchMore`:

```js
{
  videos: Video[],   // current ordered slides (read-only)
  activeIndex: number,
}
```

### Outputs

| Output | Type | Contract |
|--------|------|----------|
| `feedEl` | Vue ref | Template ref for the feed container. |
| `reelComps` | Vue ref of array | Template refs for `ReelItem` instances. |
| `videos` | Vue ref of array | Ordered slides, each with a unique `queueKey`. |
| `activeIndex` | Vue ref of number | Current slide index. |
| `loading` | Vue ref of boolean | Initial-load state. |
| `loadError` | Vue ref of string | Initial-load error message. |
| `brokenIds` | Set | IDs that failed or were blocked. |
| `activeVideo` | computed | `videos[activeIndex] ?? null`. |
| `tracker` | object | The existing `useWatchTracker()` API (`setActive`, `setPlaying`, `relocate`). |
| `transportTime` | Vue ref | From `useTransportClock`. |
| `transportPlaying` | Vue ref | From `useTransportClock`. |
| `startTransportClock` | function | Starts the 500 ms transport poll. |
| `stopTransportClock` | function | Stops the transport poll. |
| `transportAction` | function | Seek/toggle the active reel. |
| `muted` | Vue ref | From `useMediaControls`. |
| `rotations` | Vue ref | From `useMediaControls`. |
| `toggleMute` | function | From `useMediaControls`. |
| `rotationFor` | function | From `useMediaControls`. |
| `rotateActive` | function | From `useMediaControls`. |
| `toggleFavorite` | function | From `useMediaControls`. |
| `bindObserver` | function | Binds/rebinds the IntersectionObserver to the current `.reel` nodes. |
| `disconnectObserver` | function | Disconnects the observer. |
| `onReelState` | `({ index, playing }) => void` | Updates the watch tracker when the event index is active. |
| `onReelError` | `(video) => void` | Adds the video ID to `brokenIds`. |
| `scrollByOne` | `(delta) => void` | Scrolls the feed by one viewport. |
| `maybeAppend` | `() => Promise<number>` | Runs the append threshold check and appends if allowed. Returns appended count. |
| `append` | `() => Promise<number>` | Appends immediately, regardless of threshold. Returns appended count. |
| `reset` | `(videos?) => void` | Disconnects observer, clears tracker state, replaces the feed with queued videos. |
| `setVideos` | `(videos) => void` | Replaces the feed with queued videos without touching tracker/observer. |
| `removeVideo` | `(videoId) => Promise<void>` | Removes the slide, clamps the active index, rebinds, scrolls to active, resumes tracking. |
| `replaceVideo` | `(oldId, updated) => void` | Updates the matching slide in place. |

## Invariants

1. `videos` items always carry a unique `queueKey` assigned monotonically.
2. `activeIndex` never exceeds `videos.length - 1`; empty feeds use `0`.
3. `maybeAppend` never runs concurrently; the `appending` guard is internal.
4. `maybeAppend` does nothing when `isDisposed()`, `loading` (unless
   `appendWhileLoading` is set), `enabled()` is false, `videos` is empty, `maxTotal`
   is exceeded, or the remaining-slide threshold is not met.
5. `onTrim` is called only when `excess > 0`, after `nextTick`, before rebinding.
6. `removeVideo` preserves the current active item when possible and clamps when the
   removed item was last.
7. No composable function writes to `localStorage`, calls the API, changes routes, or
   touches the DOM outside `feedEl` scrolling and observer binding.

## `frontend/src/utils/feed.js`

Pure functions, no Vue or browser dependencies.

### `withQueueKeys(videos, nextKey)`

```js
withQueueKeys(videos, nextKey) -> { videos, nextKey }
```

- Returns new objects with `queueKey` set from `nextKey`, `nextKey + 1`, ...
- `nextKey` in the result is the next unused key.
- Does not mutate the input array or objects.

### `trimFeed(videos, activeIndex, maxSlides)`

```js
trimFeed(videos, activeIndex, maxSlides) -> { videos, activeIndex, excess }
```

- If `maxSlides` is not finite or `videos.length <= maxSlides`, returns the inputs
  unchanged and `excess: 0`.
- Otherwise removes the first `videos.length - maxSlides` items.
- Adjusts `activeIndex` down by `excess`, clamped to `0`.
- Does not mutate the input array.

### `filterBroken(videos, brokenIds)`

```js
filterBroken(videos, brokenIds) -> Video[]
```

- Returns videos whose `id` is not in `brokenIds`.
- Does not mutate the input.

### `avoidRepeatFirst(round, lastVideoId)`

```js
avoidRepeatFirst(round, lastVideoId) -> Video[]
```

- Returns a copy of `round`.
- If `round.length > 1` and the first item's `id === lastVideoId`, swaps the first item
  with the first later item whose ID differs.
- Returns the original order when no swap is possible.

## View adapter contract

Each view MUST:

- Call `useFeedSession` once during setup with a `fetchMore` implementation.
- Bind `feedEl` and `reelComps` to the template exactly as before.
- Keep its template DOM structure and CSS classes unchanged.
- Keep its existing API calls, localStorage keys, keyboard shortcuts, and view-specific
  state.
- Use `session.removeVideo` after a successful block/remove and
  `session.replaceVideo` after a successful move.
- Call `session.startTransportClock()` on mount and `session.stopTransportClock()` on
  unmount, or let the composable's existing lifecycle wiring do so; the observable
  behavior must remain one interval and one flush per mount.

## Non-goals

- No template extraction.
- No new dependency.
- No API client change.
- No backend change.
- No change to `useReelObserver`, `useTransportClock`, `useMediaControls`, or
  `useWatchTracker`.

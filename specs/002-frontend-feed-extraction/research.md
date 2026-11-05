# Phase 0 Research: Frontend Feed Extraction

**Feature**: `002-frontend-feed-extraction`
**Date**: 2026-11-05

## Baseline

### Duplicated files

| File | Lines | Feed-specific responsibility |
|------|-------|------------------------------|
| `frontend/src/views/ReelsView.vue` | 593 | API-backed random feed with filters and order toggle |
| `frontend/src/views/BatchView.vue` | 718 | Fixed daily batch with setup/choice/feed/empty phases and batch controls |

### Duplicated state and behavior

Both views define the same or near-identical versions of:

- `feedEl`, `reelComps`, `videos`, `activeIndex`, `loading`, `loadError`, `config`,
  `brokenIds`, `folders`, `moveMenuOpen`, `moving`, `moveError`
- `tracker = useWatchTracker()`
- `useTransportClock(...)`, `useMediaControls(...)`, `useReelObserver(...)`
- `onObserverIndex`, `onReelState`, `onReelError`
- `scrollByOne`
- `onKeydown`, `onGlobalClick`, `onMounted`, `onBeforeUnmount`
- append threshold logic (`AHEAD = 8`)
- `nextQueueKey` and queue-key assignment
- `dropFromView`/removal and observer rebinding
- move ID remapping, rotation remapping, and broken-ID cleanup
- block API call followed by removal/rebinding

### Deliberate differences

- `/` fetches random batches from `/api/videos/random` with order/folder/favorites
  filters and caps the feed at ~1900 slides.
- `/batch` cycles a fixed stored batch, shuffles each round client-side, trims to
  `MAX_SLIDES = 120`, compensates scroll after trimming, and has batch-specific phases
  and API actions.
- `/batch` updates the stored batch after a move (`batchReplace`); `/` does not.
- `/` persists folder filters; `/batch` persists batch size/folder setup.

## Options Considered

### Option A: Shared `FeedStage.vue` component plus composable

Extract both the feed markup and the feed logic into a shared component.

**Rejected** because:

- The two templates differ structurally (batch bar, setup/choice phases, filter rail
  controls), so slots and props would grow complex.
- Moving markup risks DOM/CSS changes, which the spec forbids.
- It would trigger the frontend-design workflow for a refactor that should have no
  visual delta.
- The main duplication is logic, not markup.

### Option B: Pinia store or global reactive singleton

Move feed state into a store consumed by both views.

**Rejected** because:

- The project has no store dependency; adding one violates the no-new-dependency and
  simplicity constraints.
- The two feeds are never mounted simultaneously and do not need shared global state.
- A composable scoped to each view is smaller and easier to test.

### Option C: `useFeedSession` composable plus pure helpers

Extract the duplicated session mechanics into a composable, and the deterministic
pieces into pure helpers.

**Chosen** because:

- It targets the actual duplication without touching templates or CSS.
- It preserves the existing `useReelObserver`, `useTransportClock`, `useMediaControls`,
  and `useWatchTracker` boundaries.
- Pure helpers are testable with `node --test` without a DOM or Vue component harness.
- Each view keeps its data-source strategy and view-specific UI.

## Test Strategy

### Characterization tests first

Before extracting, add tests for the pure behavior that will move:

- queue keys are unique and monotonic
- append threshold triggers only when within `ahead` of the end
- trim removes the oldest slides and adjusts the active index
- trim returns the excess count used for scroll compensation
- broken-media filtering keeps the feed alive when every candidate is broken
- round-boundary repeat avoidance swaps the first item when it matches the last item
- removal clamps the active index and rebinds
- disposal prevents further `fetchMore` calls and state updates

### Composable tests without a browser

`useFeedSession` is called directly in `node --test`. The test file provides minimal
`document`, `window`, and `localStorage` stubs, matching the existing
`frontend/tests/watch-tracker.test.js` pattern. `feedEl.value` stays `null`, so
`useReelObserver.bindObserver()` returns early and no `IntersectionObserver` is needed.
`startTransportClock()` is not called, so no timer is created.

### Manual browser smoke

Automated tests cannot prove visual or interaction equivalence. The quickstart
therefore includes a manual checklist for both `/` and `/batch`, covering scroll,
keyboard, mute/rotate/favorite, block, move, filters/order, batch create/continue/add/
remove, trim behavior, and empty states.

## Decisions

- **D1**: Extract logic only; keep both templates in place.
- **D2**: `useFeedSession` owns shared state, observer, append/trim, queue keys,
  removal/replacement, and shared composable wiring.
- **D3**: `frontend/src/utils/feed.js` owns pure queue/trim/filter/repeat helpers.
- **D4**: Views keep data loading, filters/batch controls, move/block API calls, menus,
  and templates.
- **D5**: Characterization tests precede the extraction; no new dependencies.

## Open Questions

None. The spec's Clarifications section resolves the scope questions: logic-only,
DOM/CSS unchanged, no new dependencies, API client unchanged, composable boundary
limited to shared feed mechanics.

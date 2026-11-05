# Implementation Plan: Frontend Feed Extraction

**Branch**: `002-frontend-feed-extraction` | **Date**: 2026-11-05 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/002-frontend-feed-extraction/spec.md`

## Summary

Extract the duplicated endless-feed session mechanics from `ReelsView.vue` and
`BatchView.vue` into a single Vue composable, `useFeedSession`, plus a small set of
pure helpers. The composable owns feed state, active-index tracking, observer binding,
append scheduling, queue keys, trim/scroll compensation, broken-media handling,
removal/rebinding, and the shared media/transport/watch-tracker composition. Each view
keeps its data-source strategy, filters or batch controls, move/block API calls, menus,
and template markup.

This is a behavior-preserving refactor. No backend, API, CSS, DOM, dependency, or
user-visible behavior change is allowed.

## Technical Context

**Language/Version**: JavaScript ES modules; Node.js >= 18 for tests; Vue 3 Composition API

**Primary Dependencies**: Vue 3, Vite 6, `node --test` (no new dependencies)

**Storage**: Browser `localStorage` only (`lr.order`, `lr.folders`, `lr.batchSize`,
`lr.batchFolder`, `lr.muted`); no database or API changes

**Testing**: `node --test` for pure helpers and the composable; existing frontend tests;
manual browser smoke test for both feeds

**Target Platform**: Modern browsers served by the local FastAPI app

**Project Type**: Web application (Vue 3 frontend + FastAPI backend; this feature is
frontend-only)

**Performance Goals**: Preserve current feed behavior and rendering characteristics; no
additional network requests, no extra observer churn, no visible latency change

**Constraints**: No visual/DOM/CSS changes; no changes to `frontend/src/api.js`; no new
runtime or test dependencies; no backend changes; existing tests unmodified

**Scale/Scope**: Two views (`ReelsView.vue`, `BatchView.vue`), one new composable, one
new pure-helper module, one new test file

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
|-----------|------|--------|
| I. Local-First and Private by Default | No new network calls, services, accounts, or telemetry; API usage unchanged | PASS |
| II. Filesystem and Data Containment | No backend, filesystem, move, or persistence changes; move/block behavior preserved | PASS |
| III. Accurate Analytics, Data Durability, and Stable Selection | Watch tracking wiring and 30-second session semantics preserved; selection remains in the existing backend/weights implementation | PASS |
| IV. Explicit API Contracts and Shared Core | API client and payloads unchanged; shared frontend feed core extracted without changing contracts | PASS |
| V. Test-First Quality and Simplicity | Characterization tests first; no new dependencies; one composable plus small pure helpers; net simplification | PASS |
| Frontend design clause | No visual redesign or material reshaping; design note records "preserve the existing visual system" | PASS |

**Gate result**: PASS. No violations; Complexity Tracking is not required.

## Project Structure

### Documentation (this feature)

```text
specs/002-frontend-feed-extraction/
├── plan.md              # This file
├── research.md          # Baseline analysis and design decisions
├── data-model.md        # Feed session state and strategy model
├── quickstart.md        # Verification and manual smoke checklist
├── contracts/
│   └── feed-session.md  # Composable and helper contract
├── checklists/
│   └── requirements.md  # Spec quality checklist
└── tasks.md             # Created by /speckit.tasks
```

### Source Code (repository root)

```text
frontend/
├── src/
│   ├── composables/
│   │   ├── useFeedSession.js      # NEW: shared feed session state and mechanics
│   │   ├── useMediaControls.js    # unchanged
│   │   ├── useReelObserver.js     # unchanged
│   │   ├── useStaleRequest.js     # unchanged
│   │   ├── useTransportClock.js   # unchanged
│   │   └── useWatchTracker.js     # unchanged
│   ├── utils/
│   │   ├── feed.js                # NEW: pure queue/trim helpers
│   │   └── media.js               # unchanged (scrollFeedBy reused)
│   ├── views/
│   │   ├── ReelsView.vue          # MODIFIED: consume useFeedSession
│   │   └── BatchView.vue          # MODIFIED: consume useFeedSession
│   └── api.js                     # unchanged
└── tests/
    └── feed-session.test.js       # NEW: characterization + composable tests
```

**Structure Decision**: The existing frontend layout is retained. New shared logic goes
under `frontend/src/composables/` and `frontend/src/utils/`; views remain in
`frontend/src/views/`. No component or template extraction is performed.

## Design Decisions

### D1: Composable, not a shared component

The feed templates differ materially: `/batch` has a batch bar, setup/choice/empty
phases, and batch controls; `/` has filter and order controls. Extracting a shared
`FeedStage.vue` would move markup and CSS, increasing the risk of visual changes and
triggering the frontend-design workflow. This refactor extracts logic only and keeps
both templates in place.

### D2: `useFeedSession` owns shared mechanics

The composable owns:

- `feedEl`, `reelComps`, `videos`, `activeIndex`, `loading`, `loadError`, `brokenIds`
- `activeVideo`
- the observer lifecycle via `useReelObserver`
- the append threshold (`ahead`), total cap (`maxTotal`), and trim cap (`maxSlides`)
- queue-key assignment
- trim and scroll compensation after append
- `onReelState`, `onReelError`, `scrollByOne`, `removeVideo`, `replaceVideo`
- `useWatchTracker`, `useTransportClock`, and `useMediaControls` composition

Each view supplies a `fetchMore(context)` callback that returns the next array of
videos. `/` returns an API-backed random batch; `/batch` returns a shuffled round from
the stored batch.

### D3: Pure helpers for deterministic tests

`frontend/src/utils/feed.js` exposes pure functions:

- `withQueueKeys(videos, nextKey)` returns queued videos plus the next key.
- `trimFeed(videos, activeIndex, maxSlides)` returns trimmed videos, adjusted active
  index, and the number of removed slides.
- `filterBroken(videos, brokenIds)` returns playable videos.
- `avoidRepeatFirst(round, lastVideoId)` keeps the previous behavior that avoids
  replaying the same item across a round boundary.

These are tested directly, without Vue or browser APIs. The composable is tested with a
fake `fetchMore` and a null `feedEl`, so observer binding is a no-op.

### D4: View-specific behavior stays in the view

`ReelsView` keeps order/filter state, folder persistence, config loading, and the
API-backed `fetchMore`. `BatchView` keeps batch phases, date/size/folder setup,
`batchNew`/`batchContinue`/`batchAddRandom`/`batchRemove`/`batchReplace`, and the
batch-specific `fetchMore`. Block and move API calls remain in the views; both use the
composable's `removeVideo`/`replaceVideo` to update shared state consistently.

### D5: Characterization before extraction

The first tasks capture current behavior in `frontend/tests/feed-session.test.js`:
queue keys, append threshold, trim and active-index adjustment, scroll compensation
callback, broken-media filtering, removal/rebinding, reset, and disposal. These tests
must pass against the pre-extraction behavior where they exercise pure helpers, and
against the new composable after extraction.

## Implementation Phases

1. **Baseline and characterization**: capture line counts and duplicated symbols; add
   pure-helper tests for queue, trim, and repeat avoidance.
2. **Shared helpers**: implement `utils/feed.js`.
3. **Composable**: implement `useFeedSession` with tests.
4. **Migrate `ReelsView`**: replace duplicated state/mechanics; keep filters, order,
   config, and API strategy.
5. **Migrate `BatchView`**: replace duplicated state/mechanics; keep batch phases,
   controls, trim/scroll behavior, and batch API calls.
6. **Verify and clean up**: remove dead imports/helpers, run all gates, complete the
   manual smoke checklist.

## Risks and Mitigations

| Risk | Mitigation |
|------|------------|
| Subtle observer/rebinding regression | Keep `useReelObserver` unchanged; characterization tests cover append/removal rebinding; manual smoke both feeds |
| Batch scroll jump after trim | Preserve the exact `excess * clientHeight` compensation; test the callback and smoke-test long batches |
| Watch tracking attribution changes | Do not modify `useWatchTracker`; keep `setActive`/`setPlaying` call order identical |
| Move/block behavior drift | Keep API calls in the views; share only state removal/replacement and rebinding |
| Hidden visual change | Do not edit templates or CSS; verify `git diff` has no CSS changes and the DOM structure is unchanged |
| Over-abstraction | Limit the composable to the duplicated mechanics; leave view-specific behavior in place |

## Complexity Tracking

No violations. The new composable and pure-helper module replace duplicated code; no new
dependency, store, or component layer is introduced.

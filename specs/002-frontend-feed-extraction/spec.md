# Feature Specification: Frontend Feed Extraction

**Feature Branch**: `002-frontend-feed-extraction`

**Created**: 2026-11-05

**Status**: Draft

**Input**: User description: "Refactor the duplicated endless-feed orchestration in the frontend into shared composables without changing behavior or visuals."

## Context

`frontend/src/views/ReelsView.vue` (593 lines) and `frontend/src/views/BatchView.vue`
(718 lines) independently implement the same feed-session mechanics: active-index
tracking, IntersectionObserver binding, append thresholds, queue keys, broken-media
handling, watch tracker wiring, media controls, keyboard handling, block/move actions,
and teardown. The duplication makes every feed change a two-file change and allows the
two feeds to drift.

This is a behavior-preserving frontend refactor. It is not a redesign and does not
change the backend, the API, or the rendered visual system.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Existing feed behavior is unchanged (Priority: P1)

A user scrolling `/` or `/batch` sees the same videos, transitions, controls, and
error handling as before the refactor.

**Why this priority**: A refactor that changes behavior is a regression, regardless of
how clean the code becomes. This is the primary acceptance condition.

**Independent Test**: Run the existing frontend and backend test suites and complete
the manual smoke checklist for both `/` and `/batch`. No assertion, route, CSS class,
or user-visible behavior may change.

**Acceptance Scenarios**:

1. **Given** the current feed at `/`, **When** the user scrolls, uses keyboard
   shortcuts, mutes, rotates, favorites, blocks, moves, filters, or toggles order,
   **Then** every action behaves exactly as it did before the refactor.
2. **Given** the current daily batch at `/batch`, **When** the user creates, continues,
   adds random media, removes media, blocks media, moves media, or reaches the end of
   a round, **Then** the feed behaves exactly as it did before the refactor.
3. **Given** a media item that fails to load, **When** it is encountered, **Then** it is
   skipped and the feed continues, as before.

---

### User Story 2 - Maintainers change feed behavior in one place (Priority: P2)

A maintainer can change shared feed-session behavior once and have both `/` and
`/batch` reflect it without editing two view files.

**Why this priority**: Centralization is the point of the refactor. Moving code without
a clear shared boundary provides little lasting value.

**Independent Test**: Inspect both views and confirm that feed-session state, observer
binding, append triggering, trim/scroll compensation, and teardown are owned by a
shared composable, while each view retains only its data-source-specific logic and
template.

**Acceptance Scenarios**:

1. **Given** a change to the shared append threshold, **When** it is made in the
   composable, **Then** both feeds use the new threshold without view edits.
2. **Given** a change to observer rebinding after append or trim, **When** it is made
   in the composable, **Then** both feeds reflect it without view edits.
3. **Given** either view after the refactor, **Then** it contains no duplicate
   definition of the extracted feed-session helpers.

---

### User Story 3 - The refactor stays safe and reversible (Priority: P3)

A maintainer can verify the refactor with characterization tests and the existing
quality gates, with no new dependencies, backend changes, or visual changes.

**Why this priority**: The refactor must reduce maintenance risk without adding
operational, dependency, or design risk.

**Independent Test**: Run the existing suites, the new characterization tests, and the
production build; inspect the dependency and backend diffs for changes.

**Acceptance Scenarios**:

1. **Given** the full existing test suites, **When** they run after the refactor,
   **Then** they pass without modified assertions.
2. **Given** the dependency manifest and lockfile, **Then** no new runtime dependency
   is required.
3. **Given** the backend and API client, **Then** no backend file, route, payload, or
   database schema changes.
4. **Given** the rendered views, **Then** the DOM structure and CSS classes are
   unchanged.

---

### Edge Cases

- Empty library: both views render their existing empty state without errors.
- Every candidate is broken: the feed falls back to the existing behavior rather than
  stalling.
- Append threshold reached while a fetch is in flight: no duplicate append occurs.
- Batch mode exceeds `MAX_SLIDES`: the oldest slides are trimmed and the scroll
  position is compensated so the active slide does not jump.
- The active slide is removed, blocked, or moved: the observer rebinds, the active
  index clamps, and watch tracking resumes on the correct item.
- A move fails after the file has moved but the batch bookmark update fails: the
  existing warning is preserved.
- The view unmounts while a fetch or append is in flight: no state update occurs after
  disposal.
- The daily batch becomes empty after removal or blocking: the existing empty phase is
  shown.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Feed-session state (`videos`, `activeIndex`, `loading`, `loadError`,
  `brokenIds`, `feedEl`, `reelComps`) MUST be owned by a shared composable used by both
  `ReelsView.vue` and `BatchView.vue`.
- **FR-002**: The shared composable MUST own IntersectionObserver binding and rebinding
  after append, trim, removal, block, and move, preserving the current active-index
  behavior.
- **FR-003**: The shared composable MUST support both append strategies: fetching
  random batches from the API for `/` and cycling the fixed daily batch for `/batch`.
- **FR-004**: Batch mode MUST retain its `MAX_SLIDES` trim and scroll-position
  compensation, preserving the current slide after trimming.
- **FR-005**: Both views MUST preserve all current keyboard shortcuts, scroll snap,
  autoplay/pause, watch tracking, mute, rotate, favorite, block, move, filter, order,
  and batch actions.
- **FR-006**: Both views MUST preserve the current DOM structure, CSS classes, and
  visual appearance. No redesign, restyling, or markup restructuring is allowed.
- **FR-007**: Both views MUST preserve the existing localStorage keys `lr.order`,
  `lr.folders`, `lr.batchSize`, and `lr.batchFolder`.
- **FR-008**: No new runtime dependencies, frontend build dependency, backend change,
  API payload change, or database schema change is allowed.
- **FR-009**: The extracted feed-session logic MUST be testable with `node --test`
  without mounting Vue components or adding a test framework.
- **FR-010**: Characterization tests MUST be written before the extraction and MUST
  pass against the current behavior, covering append, trim, active-index, scroll
  compensation, broken-media filtering, and disposal.
- **FR-011**: The duplicated feed-session code MUST be removed from both views. Each
  view MUST retain only its data-source-specific logic, its template, and its
  view-specific UI state.
- **FR-012**: The refactor MUST NOT change user-visible behavior in any edge case,
  including empty libraries, broken media, blocked media, move failures, and an empty
  daily batch.

### Key Entities

- **Feed session**: The shared state and lifecycle for an endless vertical feed:
  ordered videos, active index, loading/error state, broken-media IDs, the feed
  element, and the rendered reel component references.
- **Data-source strategy**: The view-supplied behavior that produces the next slides:
  API-backed random batches for `/`, fixed-batch cycling with trimming for `/batch`.
- **View adapter**: `ReelsView.vue` or `BatchView.vue`; owns filters, batch controls,
  menus, and template markup, and delegates feed mechanics to the shared composable.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of the existing backend and frontend tests pass without modified
  assertions.
- **SC-002**: `npm --prefix frontend test` and `npm --prefix frontend run build` both
  pass.
- **SC-003**: `git diff` shows zero changes under `backend/`, zero changes to
  `frontend/src/api.js`, zero changes to CSS files, and zero dependency changes.
- **SC-004**: The manual smoke checklist for `/` and `/batch` passes with behavior
  identical to the pre-refactor baseline.
- **SC-005**: The feed-session helpers are defined once in a shared module; neither
  view contains a duplicate definition of the extracted state, observer, append, trim,
  or teardown logic.
- **SC-006**: New `node --test` characterization tests cover append, trim,
  active-index, scroll compensation, broken-media filtering, and disposal, and all
  pass.

## Clarifications

### Session 2026-11-05

- Q: Should the feed template markup also be extracted into a shared component?
  A: No. This refactor is logic-only. Keeping the templates in place avoids DOM and CSS
  changes and keeps the behavior-preservation surface small.
- Q: Is visual equivalence enough, or must the DOM be byte-identical?
  A: The DOM structure and CSS classes must be unchanged. No visual or markup redesign.
- Q: Are new frontend test dependencies allowed?
  A: No. Tests must run with the existing `node --test` setup.
- Q: Can `frontend/src/api.js` change?
  A: No. The refactor must consume the existing API client as-is.
- Q: What is the target composable boundary?
  A: Shared feed-session state, observer lifecycle, append triggering, trim/scroll
  compensation, broken-media filtering, and teardown. View-specific filters, batch
  controls, menus, and template markup stay in the views.

## Out of Scope

- Visual redesign, CSS changes, or markup restructuring.
- Extracting the feed template into a shared Vue component.
- Changes to `ReelsItem.vue`, `ConfigPanel.vue`, `StatCard.vue`, or the dashboard.
- Changes to `frontend/src/api.js`, backend routes, services, database schema, or API
  contracts.
- New runtime or test dependencies.
- New feed features or behavior changes.

## Assumptions

- The existing `useReelObserver`, `useMediaControls`, `useTransportClock`, and
  `useWatchTracker` composables remain unchanged and are composed by the new feed
  session composable.
- The current behavior of `/` and `/batch` is the acceptance baseline.
- The existing frontend tests and production build are the quality baseline.
- The refactor may add one shared composable and one test file; it may also add small
  pure helpers if they are covered by tests.
- The frontend-design skill is not triggered because there is no visual redesign; the
  plan will record a short "no visual change" design note for the constitution.

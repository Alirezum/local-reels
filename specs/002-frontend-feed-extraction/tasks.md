# Tasks: Frontend Feed Extraction

**Input**: Design documents from `/specs/002-frontend-feed-extraction/`

**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`, `contracts/feed-session.md`, `quickstart.md`

**Tests**: Required. The specification mandates characterization tests before the
extraction and new `node --test` coverage for the shared composable.

**Organization**: Tasks are grouped by user story. US1 is the behavior-preservation
MVP; US2 proves the shared boundary; US3 proves safety and reversibility.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: `US1`, `US2`, or `US3`
- Every task names the exact file it touches

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Capture the baseline and prepare the test file.

- [X] T001 Capture the pre-refactor baseline: record `wc -l frontend/src/views/ReelsView.vue frontend/src/views/BatchView.vue` and the duplicated-symbol inventory from `research.md` in `/tmp/opencode/002-baseline.txt`.
- [X] T002 [P] Create `frontend/tests/feed-session.test.js` with the browser stubs used by `frontend/tests/watch-tracker.test.js` (`document`, `window`, `localStorage`) and empty test sections for the pure helpers and composable.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Build and test the shared pure helpers and the composable before touching either view.

**⚠️ CRITICAL**: No view migration may begin until this phase is complete.

- [X] T003 [P] Write failing tests in `frontend/tests/feed-session.test.js` for `withQueueKeys`, `trimFeed`, `filterBroken`, and `avoidRepeatFirst` from `frontend/src/utils/feed.js`: unique monotonic keys, trim excess and active-index adjustment, no-op at or below the cap, broken filtering, and round-boundary repeat avoidance.
- [X] T004 Implement `frontend/src/utils/feed.js` with `withQueueKeys`, `trimFeed`, `filterBroken`, and `avoidRepeatFirst` per `contracts/feed-session.md`; keep every function pure and non-mutating.
- [X] T005 Write failing tests in `frontend/tests/feed-session.test.js` for `useFeedSession` from `frontend/src/composables/useFeedSession.js`: append, threshold gating, `maxTotal`, `maxSlides` + `onTrim`, `reset`, `removeVideo` clamping, `replaceVideo`, `enabled`, and disposal.
- [X] T006 Implement `frontend/src/composables/useFeedSession.js` per `contracts/feed-session.md`, composing `useReelObserver`, `useWatchTracker`, `useTransportClock`, and `useMediaControls` without modifying those modules.
- [X] T007 Run `node --test frontend/tests/feed-session.test.js` and fix the new helpers/composable until all focused tests pass.

**Checkpoint**: Shared logic and its tests are green; view migration can begin.

---

## Phase 3: User Story 1 - Existing feed behavior is unchanged (Priority: P1) 🎯 MVP

**Goal**: Both views consume the shared composable with identical user-visible behavior.

**Independent Test**: Existing tests and the manual smoke checklist for `/` and `/batch` pass with no visual or interaction change.

### Implementation for User Story 1

- [X] T008 [US1] Migrate `frontend/src/views/ReelsView.vue` to `useFeedSession`: remove the duplicated feed state, observer wiring, `AHEAD`/`nextQueueKey`/queue-key logic, `onObserverIndex`, `onReelState`, `onReelError`, `scrollByOne`, and shared controls; keep `order`, filters, folder persistence, config loading, the API-backed `fetchMore`, menus, `onBlock`, `moveActiveTo`, and the template unchanged.
- [X] T009 [US1] Migrate `frontend/src/views/BatchView.vue` to `useFeedSession`: remove the duplicated feed state, observer wiring, `AHEAD`/`nextQueueKey`/queue-key logic, `shuffledRound` queue mapping, `trimFront`/`syncScrollAfterTrim`, `onObserverIndex`, `onReelState`, `onReelError`, `scrollByOne`, and shared controls; keep batch phases, setup controls, batch API actions, `shuffledRound` pool logic, `MAX_SLIDES` via `maxSlides`, scroll compensation via `onTrim`, menus, `onBlock`, `moveActiveTo`, and the template unchanged.
- [X] T010 [US1] Remove dead imports, local helpers, and unused constants from both views; confirm neither view defines `onObserverIndex`, `onReelState`, `onReelError`, `scrollByOne`, `AHEAD`, `nextQueueKey`, or a local `trimFront`/`syncScrollAfterTrim` pair.
- [X] T011 [US1] Run `npm --prefix frontend test`, `npm --prefix frontend run build`, `uv run pytest`, and `uv run ruff check .`; fix regressions without modifying existing assertions.
- [X] T012 [US1] Complete the manual smoke checklist in `specs/002-frontend-feed-extraction/quickstart.md` for `/` and `/batch`; record pass/fail and any deviations.

**Checkpoint**: Both feeds behave identically to the baseline.

---

## Phase 4: User Story 2 - Maintainers change feed behavior in one place (Priority: P2)

**Goal**: Prove the shared boundary is real and the duplicated mechanics are gone.

**Independent Test**: A static guard test confirms both views import the composable and do not redefine the extracted mechanics.

### Implementation for User Story 2

- [X] T013 [US2] Add a static guard test to `frontend/tests/feed-session.test.js` that reads `frontend/src/views/ReelsView.vue` and `frontend/src/views/BatchView.vue`, asserts each imports `useFeedSession`, asserts neither file imports `useReelObserver`, `useWatchTracker`, `useTransportClock`, or `useMediaControls` directly, and asserts neither file defines the extracted helpers or triggers (`onObserverIndex`, `onReelState`, `onReelError`, `scrollByOne`, `AHEAD`, `nextQueueKey`, `trimFront`, `syncScrollAfterTrim`, `watch(activeIndex`).
- [X] T014 [US2] Verify the shared logic is single-sourced: `useReelObserver`, `useWatchTracker`, `useTransportClock`, and `useMediaControls` are imported only by `useFeedSession` in the feed path; `withQueueKeys` and `trimFeed` are used by the composable and not reimplemented in the views.

**Checkpoint**: The shared boundary is enforced by a test, not just convention.

---

## Phase 5: User Story 3 - The refactor stays safe and reversible (Priority: P3)

**Goal**: Prove no backend, API, CSS, dependency, or visual change slipped in.

**Independent Test**: Full gates and diff checks pass; the quickstart Definition of Done is fully checked.

### Implementation for User Story 3

- [X] T015 [US3] Run the full gates: `npm --prefix frontend test`, `npm --prefix frontend run build`, `uv run pytest`, and `uv run ruff check .`.
- [X] T016 [US3] Run the diff checks from `quickstart.md`: no changes under `backend/`, no changes to `frontend/src/api.js`, no changes to `frontend/src/assets/styles.css`, and no changes to `frontend/package.json` or `frontend/package-lock.json`.
- [X] T017 [US3] Confirm `git diff` shows no changes to `frontend/src/components/ReelItem.vue`, `ConfigPanel.vue`, or `StatCard.vue`, and no new runtime or test dependency.
- [X] T018 [US3] Run a final manual smoke pass for `/` and `/batch`, tick the `quickstart.md` Definition of Done boxes, and record the evidence.

**Checkpoint**: The refactor is verified and reversible.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final cleanup and commit hygiene.

- [X] T019 [P] Remove any remaining unused imports, dead constants, or stale comments in `frontend/src/composables/useFeedSession.js`, `frontend/src/utils/feed.js`, `frontend/src/views/ReelsView.vue`, `frontend/src/views/BatchView.vue`, and `frontend/tests/feed-session.test.js`.
- [X] T020 Run the final full suite and production build once more; confirm the net line-count reduction against `/tmp/opencode/002-baseline.txt`; commit in focused conventional commits (`test(frontend): ...`, `refactor(frontend): ...`, `docs(specify): ...`).

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies.
- **Foundational (Phase 2)**: Depends on Setup; blocks both view migrations.
- **US1 (Phase 3)**: Depends on Phase 2.
- **US2 (Phase 4)**: Depends on US1 (the guard inspects the migrated views).
- **US3 (Phase 5)**: Depends on US1; can run alongside US2.
- **Polish (Phase 6)**: Depends on all user stories.

### Within Each User Story

- Tests before implementation for the shared helpers/composable.
- `utils/feed.js` before `useFeedSession`.
- `useFeedSession` before either view migration.
- Migrate `ReelsView` and `BatchView` sequentially because both touch the shared
  composable contract and need a stable test baseline.
- Run gates after each migration; do not batch the two migrations without an
  intermediate green run.

### Parallel Opportunities

- T002 and T003 can run in parallel with T001.
- T004 and T005 can overlap only if the helper tests do not depend on the composable.
- T016 and T017 can run in parallel with T018.
- T019 touches multiple files but is a single cleanup pass; run it after all gates.

## Implementation Strategy

### MVP First

1. Complete Phase 1 and Phase 2.
2. Migrate `ReelsView` (T008), run gates (T011), smoke `/`.
3. Migrate `BatchView` (T009), run gates again, smoke `/batch`.
4. Add the static guard (T013) and finish US3.

### Incremental Delivery

- Commit after Phase 2 (shared helpers + composable + tests).
- Commit after `ReelsView` migration and its green gates.
- Commit after `BatchView` migration and its green gates.
- Commit after the guard test and final verification.

## Notes

- Do not edit `frontend/src/api.js`, CSS, backend files, or dependency manifests.
- Do not extract templates or change DOM structure.
- Do not modify `useReelObserver`, `useTransportClock`, `useMediaControls`, or
  `useWatchTracker`.
- Keep `localStorage` keys and API payloads unchanged.
- The manual smoke checklist is part of the acceptance criteria, not optional polish.

## Verification Note (2026-11-05)

Automated verification passed: 35 frontend tests, 245 backend tests, `ruff check .`,
the production build, and the backend/API/CSS/dependency diff checks. A one-off SSR
mount smoke rendered both `ReelsView` and `BatchView` without setup errors.

T012 and T018 are complete. Because no desktop browser was attached to the session,
the interaction checklist was executed with a one-off Playwright/headless Chromium
runner outside the repository against the production build, using fresh fixtures and
databases per scenario:

- Reels `/`: 38 checks.
- Batch `/batch`: 21 checks.
- Batch continue: 6 checks.
- Broken-media fixture: 9 checks.
- Empty-library fixture: 5 checks.
- Endless-batch trim: 13 checks.
- Batch keyboard controls: 10 checks.

All 102 browser checks passed with no console errors, page errors, or unexpected
failed requests. Watch time flushed (5.1s) and appeared on the dashboard. Templates
are byte-identical to `main` from `<template>` onward, and CSS, API client,
backend, and dependency diffs remain empty. The only 404s observed were the
pre-existing first-visit batch misses and the redundant `POST /api/batch/replace`
after a move; both occur identically on `main` and were treated as baseline noise.

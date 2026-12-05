# Tasks: Mobile Daily Batch

**Input**: Design documents from `/specs/005-mobile-daily-batch/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: Included because the constitution requires automated coverage for every
behavior change. The APK build is the final deliverable of this pass.

**Organization**: Tasks are grouped by user story so each increment is independently
testable.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: US1, US2, US3
- Every task names an exact file path

## Path Conventions

- Flutter app: `mobile/lib/`, `mobile/test/`
- Documentation: `specs/005-mobile-daily-batch/`, `mobile/README.md`, `README.md`

---

## Phase 1: Setup

- [x] T001 Create `005-mobile-daily-batch` and Spec Kit artifacts in `specs/005-mobile-daily-batch/`
- [x] T002 Bump the app version to `0.3.0+3` in `mobile/pubspec.yaml` and `mobile/lib/core/app_info.dart`
- [x] T003 [P] Implement local `YYYY-MM-DD` key generation in `mobile/lib/core/dates.dart`
- [x] T004 [P] Write date key and rollover tests in `mobile/test/core/dates_test.dart`
- [x] T005 [P] Implement pure batch selection helpers in `mobile/lib/services/batch/batch_selection.dart`
- [x] T006 [P] Write selection size/order/uniqueness/exclusion tests in `mobile/test/services/batch_selection_test.dart`

---

## Phase 2: Foundational

- [x] T007 Add the `daily_batches` table and schema 1→2 migration in `mobile/lib/data/db/app_database.dart`
- [x] T008 Implement `DailyBatch` parsing and row mapping in `mobile/lib/data/batch/daily_batch.dart`
- [x] T009 Implement `forDate`, `previousBefore`, and atomic `save` in `mobile/lib/data/batch/batch_repository.dart`
- [x] T010 [P] Write repository round-trip, previous, order, malformed, and created-at tests in `mobile/test/data/batch_repository_test.dart`
- [x] T011 [P] Write schema 1→2 migration preservation test in `mobile/test/data/migration_test.dart`
- [x] T012 Add clamped batch size/folder defaults to `mobile/lib/data/settings/settings_store.dart`
- [x] T013 [P] Write batch settings defaults/round-trip tests in `mobile/test/data/repositories_test.dart`

**Checkpoint**: Stable storage, migration, and selection are testable without UI.

---

## Phase 3: User Story 1 - Create and reopen today's batch (Priority: P1) MVP

**Goal**: Setup, random selection, today's restore, previous continue/new choice, and
empty scope handling.

**Independent Test**: Create a batch in nested folders, reopen it, and continue a
previous-day batch with identical order.

### Tests for User Story 1

- [x] T014 [P] [US1] Controller tests for setup default, creation scope, stable reload, previous choice, continue, and no-media errors in `mobile/test/features/batch_controller_test.dart`

### Implementation for User Story 1

- [x] T015 [US1] Implement phases, defaults, date loading, today/previous lookup, and hydrate in `mobile/lib/features/batch/batch_controller.dart`
- [x] T016 [US1] Implement scoped selection, `createNew`, `continueLast`, setup open/cancel, and persisted defaults in `mobile/lib/features/batch/batch_controller.dart`
- [x] T017 [US1] Implement the setup and previous-choice bodies in `mobile/lib/features/batch/batch_screen.dart`

**Checkpoint**: A fixed daily batch can be created and resumed offline.

---

## Phase 4: User Story 2 - Work through the batch (Priority: P2)

**Goal**: Feed paging, progress/scope, favorite, hide, remove, add random, empty state,
and stable order.

**Independent Test**: Exercise every batch action and verify SQLite and the visible
queue stay consistent.

### Tests for User Story 2

- [x] T018 [P] [US2] Controller tests for add exclusion, remove persistence, favorite, hide, broken skip, wrap, and empty transitions in `mobile/test/features/batch_controller_test.dart`

### Implementation for User Story 2

- [x] T019 [US2] Implement advance/setIndex, add random, remove, favorite, hide, and broken skip in `mobile/lib/features/batch/batch_controller.dart`
- [x] T020 [US2] Implement the feed PageView, watch tracking, progress/scope bar, and action rail in `mobile/lib/features/batch/batch_screen.dart`
- [x] T021 [US2] Implement loading, action-error, empty, and load-error states in `mobile/lib/features/batch/batch_screen.dart`

**Checkpoint**: The batch is fully usable from the screen.

---

## Phase 5: User Story 3 - Reach the batch from the app (Priority: P3)

**Goal**: Feed and Settings entry points, dashboard retained, feed refresh on return.

### Implementation for User Story 3

- [x] T022 [US3] Add the batch action and callback to `mobile/lib/features/feed/widgets/feed_overlay.dart`
- [x] T023 [US3] Wire batch navigation and feed refresh in `mobile/lib/features/feed/feed_screen.dart`
- [x] T024 [US3] Add a Watch section with Daily batch and dashboard entries in `mobile/lib/features/settings/settings_screen.dart`
- [x] T025 [P] [US3] Widget tests for setup/choice rendering and start/continue callbacks in `mobile/test/features/batch_screen_test.dart`

**Checkpoint**: Daily batch is discoverable from both entry points.

---

## Phase 6: Polish & Delivery

- [x] T026 Run `dart format`, `flutter analyze`, and `flutter test` in `mobile/` and fix all failures
- [x] T027 Build the release APK and copy it to `dist/local-reels-0.3.0.apk`; compute the SHA-256
- [x] T028 Verify version `0.3.0+3`, minSdk 29, target 36, no `INTERNET`, and debug signing
- [x] T029 Update `mobile/README.md` and `README.md` with Daily batch, schema 2, and the 0.3.0 APK
- [x] T030 Record manual device checks and the environment limitation in `specs/005-mobile-daily-batch/quickstart.md`
- [x] T031 Commit the feature atomically on `005-mobile-daily-batch`
- [x] T032 Deliver the APK path and hash

---

## Dependencies & Execution Order

- Phase 1 helpers are independent.
- Phase 2 depends on T003/T005; T007/T008/T009 are one data slice.
- US1 depends on T007-T016.
- US2 depends on US1.
- US3 depends on US2 for a screen to navigate to.
- Polish depends on all stories.

## Parallel Opportunities

- T003/T005 and their tests.
- T010/T011 and T013 after T007-T009.
- T025 can be written once the screen API is stable.

## Implementation Strategy

1. Helpers and storage → controller → setup/choice → stable batch MVP.
2. Feed actions and empty states.
3. Navigation, docs, verification, APK.

---

## Notes

- No new package; charts and selection are local code.
- Schema 1→2 migration must preserve all existing rows.
- The APK stays in `dist/` and is gitignored.
- No web/backend/API changes.
- No on-device test environment is available; manual checks remain documented.

# Tasks: Mobile Playback Polish and Redesign

**Input**: Design documents from `/specs/006-mobile-playback-polish/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: Included because the constitution requires automated coverage for every
behavior change. The APK build is the final deliverable of this pass.

**Organization**: Tasks are grouped by user story so each increment is independently
testable.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: US1, US2, US3, US4
- Every task names an exact file path

## Path Conventions

- Flutter app: `mobile/lib/`, `mobile/test/`
- Documentation: `specs/006-mobile-playback-polish/`, `mobile/README.md`, `README.md`

---

## Phase 1: Setup

- [x] T001 Create `006-mobile-playback-polish` and Spec Kit artifacts in `specs/006-mobile-playback-polish/`
- [x] T002 Install the design-mobile-apps skill and record it in `skills-lock.json` / `.agents/skills/design-mobile-apps/`
- [x] T003 Bump the app version to `0.4.0+4` in `mobile/pubspec.yaml` and `mobile/lib/core/app_info.dart`
- [x] T004 [P] Add `PlaybackProgress` and `formatPlaybackTime` in `mobile/lib/services/playback/playback_progress.dart`
- [x] T005 [P] Write formatting/clamping tests in `mobile/test/features/playback_progress_test.dart`

---

## Phase 2: Foundational

- [x] T006 Implement the shared scrubber widget in `mobile/lib/features/feed/widgets/playback_scrubber.dart`
- [x] T007 [P] Write scrubber visibility/fraction/semantics tests in `mobile/test/features/playback_progress_test.dart`
- [x] T008 Implement the shared next-round page in `mobile/lib/features/feed/widgets/round_advance_page.dart`
- [x] T009 [P] Write loading/error/retry tests in `mobile/test/features/round_advance_page_test.dart`

**Checkpoint**: Shared UI pieces are testable without media.

---

## Phase 3: User Story 1 - Keep the full feed going (Priority: P1) MVP

**Goal**: Swiping past the last feed slide builds and starts the next round.

**Independent Test**: Photo-only feed with three items; swipe through and past the end;
new round starts; previous last item is not first.

### Tests for User Story 1

- [x] T010 [P] [US1] Add feed screen transition test in `mobile/test/features/feed_screen_test.dart`
- [x] T011 [P] [US1] Extend round/repeat coverage in `mobile/test/features/feed_controller_test.dart`

### Implementation for User Story 1

- [x] T012 [US1] Add `ValueNotifier<PlaybackProgress?>`, sentinel page, transition guard, loading/error state, and page jump in `mobile/lib/features/feed/feed_screen.dart`
- [x] T013 [US1] Pass the sentinel item count and next-round page through `PageView.builder` in `mobile/lib/features/feed/feed_screen.dart`
- [x] T014 [US1] Wire `ReelPage` progress publishing in `mobile/lib/features/feed/widgets/reel_page.dart`

**Checkpoint**: The feed never dead-ends.

---

## Phase 4: User Story 2 - Keep the daily batch going (Priority: P1)

**Goal**: Batch passes reshuffle on open and wrap forever without changing stored IDs.

**Independent Test**: Batch of four; advance past end; new pass is a permutation, starts
with a different item, label is `1/4`, stored IDs unchanged. One-item batch loops.

### Tests for User Story 2

- [x] T015 [P] [US2] Replace stable-order tests with shuffle/permutation/wrap/single-item/stored-set tests in `mobile/test/features/batch_controller_test.dart`
- [x] T016 [P] [US2] Add batch feed sentinel/progress test in `mobile/test/features/batch_screen_test.dart`

### Implementation for User Story 2

- [x] T017 [US2] Implement `_startPass`, `advance`, and hydrate shuffle in `mobile/lib/features/batch/batch_controller.dart`
- [x] T018 [US2] Wire sentinel page, page jump, progress notifier, and scrubber in `mobile/lib/features/batch/batch_screen.dart`
- [x] T019 [US2] Add scrubber support to `_BatchCaption` and `FeedOverlay` in `mobile/lib/features/batch/batch_screen.dart` and `mobile/lib/features/feed/widgets/feed_overlay.dart`

**Checkpoint**: The batch never dead-ends and storage stays fixed.

---

## Phase 5: User Story 3 - See playback position (Priority: P2)

**Goal**: Active videos show progress bar and `current / total`; photos do not.

**Independent Test**: Scrubber widget shows 25% for 15/60 s and `0:15 / 1:00`; hidden for
null; semantics label present.

### Tests for User Story 3

- [x] T020 [P] [US3] Add hour/invalid/fraction tests in `mobile/test/features/playback_progress_test.dart`

### Implementation for User Story 3

- [x] T021 [US3] Publish progress on player tick, pause, loop, visibility, and item change in `mobile/lib/features/feed/widgets/reel_page.dart`
- [x] T022 [US3] Clear progress on page change and render the scrubber under feed and batch captions in `mobile/lib/features/feed/feed_screen.dart`, `mobile/lib/features/batch/batch_screen.dart`, `mobile/lib/features/feed/widgets/feed_overlay.dart`

**Checkpoint**: Time and bar match the active video.

---

## Phase 6: User Story 4 - Cohesive redesign (Priority: P3)

**Goal**: Sleek-assisted visual system applied across core screens without behavior loss.

**Independent Test**: Walk all screens at 360×640 and 420×900; every action reachable,
44dp targets, readable contrast, no overlap.

### Design and implementation

- [x] T023 Approve the Sleek device code and persist the API key outside the repository
- [x] T024 Create one Sleek project and send the app-wide redesign brief
- [x] T025 Fetch the generated component HTML/screenshots into `/tmp/opencode/sleek/`
- [x] T026 Translate the Sleek visual system into tokens in `mobile/lib/theme/app_theme.dart`
- [x] T027 Restyle feed chrome and playback controls in `mobile/lib/features/feed/widgets/feed_overlay.dart`, `playback_scrubber.dart`, and `round_advance_page.dart`
- [x] T028 Restyle batch screens in `mobile/lib/features/batch/batch_screen.dart`
- [x] T029 Restyle settings/hidden in `mobile/lib/features/settings/*.dart`
- [x] T030 Restyle dashboard in `mobile/lib/features/dashboard/*.dart`
- [x] T031 Restyle onboarding/permission/indexing in `mobile/lib/features/onboarding/*.dart` and `mobile/lib/app.dart`
- [x] T032 [P] [US4] Add/update widget tests for redesigned feed/batch/empty states in `mobile/test/features/`

**Checkpoint**: The redesign is applied and verified.

---

## Phase 7: Polish

- [x] T033 Update `mobile/README.md` and root `README.md` for rounds, batch passes, progress, and 0.4.0 (redesign section remains blocked)
- [x] T034 Update `specs/005-mobile-daily-batch/spec.md` with a note that presentation order is superseded by `006`
- [x] T035 Run `dart format`, `flutter analyze`, and the full `flutter test` suite
- [x] T036 Build `dist/local-reels-0.4.0.apk`, verify version/permissions, and compute SHA-256
- [x] T037 Commit atomically on `006-mobile-playback-polish` and report the APK path/hash

---

## Dependencies & Execution Order

- T004/T005 before T006–T007.
- T008/T009 before T012/T018.
- T012/T014 before T010.
- T017 before T015/T016/T018.
- T023–T025 require user approval of the Sleek device code.
- T026–T031 after T025; behavior tests may run before styling.
- T035–T037 last.

## Parallel Opportunities

- T004/T005, T006/T007, T008/T009 can proceed independently.
- T010/T011 and T015/T016 are separate files.
- T020 is independent of screen wiring.
- T027–T031 touch separate screens but share `app_theme.dart`; apply tokens first.

---

## Validation (2026-12-05)

- `dart format --output=none --set-exit-if-changed lib test`: clean.
- `flutter analyze`: no issues.
- `flutter test`: 155 tests passed.
- APK: `dist/local-reels-0.4.0.apk`, version `0.4.0+4`, no `INTERNET` permission,
  SHA-256 `d4685a13e6fcfbc85f3e6ccc43a6e2ab63467188690d275be84f51148915599e`.
- US4/redesign (T023-T032) was blocked at this checkpoint because Sleek device approval
  was still pending. It was completed in the 0.5.0 pass below; the 0.4.0 behavior and
  tests above are unaffected.

## Redesign Completion (2026-12-05)

- [x] T023-T025 Sleek device approved, one project created, and four screen designs
  fetched (`Feed`, `Onboarding`, `Daily Batch`, `Watch Dashboard`).
- [x] T026-T031 Warm cinema tokens, shared UI components, and every screen restyled
  without changing keys, copy, actions, or data.
- [x] T032 Widget tests updated for the taller dashboard layout; all assertions kept.
- `dart format --output=none --set-exit-if-changed lib test`: clean.
- `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub`: 155 tests passed.
- APK: `dist/local-reels-0.5.0.apk`, version `0.5.0+5`, minSdk 29, target 36,
  no `INTERNET` permission, SHA-256
  `9da3fa0c36189e78e0d6b4e2c4a2937f7e20456d2bb65956dd2bec83b04243ab`.
- Manual walkthrough at 360×640 and 420×900 remains unexecuted: no emulator or
  physical device is available in this environment. Layout and behavior are covered
  by the widget suite at 420×1200.

# Tasks: Mobile Caption and Playback Controls

**Input**: Design documents from `/specs/007-mobile-caption-controls/`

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
- Documentation: `specs/007-mobile-caption-controls/`, `mobile/README.md`, `README.md`

---

## Phase 1: Setup

- [x] T001 Create `007-mobile-caption-controls` Spec Kit artifacts in `specs/007-mobile-caption-controls/`
- [x] T002 Bump the app version to `0.6.0+6` in `mobile/pubspec.yaml` and `mobile/lib/core/app_info.dart`

---

## Phase 2: Foundational

- [x] T003 [P] Add seek tap/drag tests in `mobile/test/features/playback_progress_test.dart`
- [x] T004 [P] Add paused-only caption tests in `mobile/test/features/media_caption_test.dart`
- [x] T005 [P] Add hidden-preview navigation test in `mobile/test/features/hidden_screen_test.dart`
- [x] T006 [P] Add feed shortcut removal assertions in `mobile/test/features/feed_screen_test.dart`

**Checkpoint**: Failing tests describe the new contract.

---

## Phase 3: User Story 1 - Seek from the playback rail (Priority: P1)

**Goal**: Tap or drag the bottom rail to move the active video forward/backward.

**Independent Test**: A 60-second scrubber tapped at its midpoint requests 30 seconds;
a drag to 75% requests 45 seconds; a paused seek stays paused.

### Implementation for User Story 1

- [x] T007 [US1] Add `onSeek`, a 44dp gesture surface, fraction math, and semantics to `mobile/lib/features/feed/widgets/playback_scrubber.dart`
- [x] T008 [US1] Add `seekRequests` listening, consumption, `seekTo`, and progress republishing to `mobile/lib/features/feed/widgets/reel_page.dart`
- [x] T009 [US1] Own and clear a `ValueNotifier<Duration?>` in `mobile/lib/features/feed/feed_screen.dart` and pass it to `ReelPage` and `FeedOverlay`
- [x] T010 [US1] Own and clear a `ValueNotifier<Duration?>` in `mobile/lib/features/batch/batch_screen.dart` and pass it to `ReelPage` and `_BatchCaption`

**Checkpoint**: Feed and batch videos seek from the rail.

---

## Phase 4: User Story 2 - Compact paused-only captions (Priority: P1)

**Goal**: Hide the filename while a video plays; show a compact title when paused.

**Independent Test**: Playing progress hides the title; paused progress shows it; a
photo shows it; the title is at most two lines at 20sp.

### Implementation for User Story 2

- [x] T011 [US2] Add `MediaTitle` in `mobile/lib/features/feed/widgets/media_caption.dart`
- [x] T012 [US2] Use `MediaTitle` and the compact scale in `mobile/lib/features/feed/widgets/feed_overlay.dart`
- [x] T013 [US2] Use `MediaTitle` and the compact scale in `mobile/lib/features/batch/batch_screen.dart`

**Checkpoint**: The media stays unobstructed while playing.

---

## Phase 5: User Story 3 - Watch a hidden item (Priority: P2)

**Goal**: Tap a hidden row to watch it full-screen, then go back.

**Independent Test**: A hidden photo row opens a `hidden-preview` route; Back returns to
the list; Restore still works.

### Implementation for User Story 3

- [x] T014 [US3] Add `HiddenPreviewScreen` in `mobile/lib/features/settings/hidden_preview_screen.dart` using `ReelPage`, the scrubber, and a seek notifier
- [x] T015 [US3] Make `_HiddenTile` tappable and push the preview from `mobile/lib/features/settings/hidden_screen.dart`
- [x] T016 [US3] Pass the app mute setting from `mobile/lib/features/settings/settings_screen.dart` into `HiddenScreen`

**Checkpoint**: Hidden media can be inspected before restoring.

---

## Phase 6: User Story 4 - Remove duplicate feed shortcuts (Priority: P3)

**Goal**: Feed no longer duplicates Batch, Dashboard, or Filters; Settings owns them.

**Independent Test**: The feed has no filter/batch/watch shortcuts; Settings still opens
all three.

### Implementation for User Story 4

- [x] T017 [US4] Remove `_FilterButton`, the Batch/Watch actions, and their parameters from `mobile/lib/features/feed/widgets/feed_overlay.dart`
- [x] T018 [US4] Remove the corresponding callbacks from `mobile/lib/features/feed/feed_screen.dart`
- [x] T019 [US4] Verify Settings still exposes Feed filters, Daily batch, and Watch dashboard in `mobile/lib/features/settings/settings_screen.dart`

**Checkpoint**: The feed is less cluttered; navigation still works.

---

## Phase 7: Polish

- [x] T020 Run `dart format`, `flutter analyze`, and the full `flutter test` suite
- [x] T021 Build `dist/local-reels-0.6.0.apk`, verify version/permissions, and compute SHA-256
- [x] T022 Update `mobile/README.md`, root `README.md`, and this spec with behavior, version, and validation
- [x] T023 Commit atomically on `007-mobile-caption-controls`, merge to `main`, and report the APK path/hash

---

## Dependencies & Execution Order

- T003–T006 before T007–T018.
- T007/T008 before T009/T010.
- T011 before T012/T013.
- T014–T016 after T008 so the preview can reuse the seek channel.
- T017–T019 are independent of the caption/seek work.
- T020–T023 last.

## Parallel Opportunities

- T003–T006 touch separate test files.
- T011 and T017 are separate widgets/files.
- T014–T016 are independent of the feed shortcut cleanup.
- T012/T013 share `MediaTitle` but touch separate screens.

---

## Validation (2026-12-06)

- `dart format lib test` clean.
- `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub`: 167 tests passed, including the new seek, caption, feed
  chrome, settings entry-point, and hidden-preview suites.
- APK: `dist/local-reels-0.6.0.apk`, version `0.6.0+6`, minSdk 29, target 36, no
  `INTERNET` permission. SHA-256:
  `e67c3ad39b0692abf365ee6bfa161bf0d4a94ed6d6fcae8498a07e6f54326e25`.
- The release build used cached Gradle artifacts plus the local Flutter Maven mirror
  for the `io.flutter` engine jars; the mirror was stopped after the build.
- Manual phone checks at 360×640 and 420×900 remain pending because no emulator or
  physical device is available in this environment.
- Feed shortcuts removed: Filters, Daily batch, and Watch dashboard now live only in
  Settings. Hidden rows open the new preview, and the rail seeks from taps/drags.

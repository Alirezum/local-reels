# Tasks: Native Offline Reels App

**Input**: Design documents from `/specs/003-native-reels-mvp/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: Included because the constitution requires automated coverage for every
behavior change and the plan defines pure-logic and widget test layers.

**Organization**: Tasks are grouped by user story so each increment is independently
testable. The APK build is the final deliverable of this pass.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: US1, US2, US3, US4
- Every task names an exact file path

## Path Conventions

- Flutter app: `mobile/lib/`, `mobile/test/`, `mobile/integration_test/`
- Platform shells: `mobile/android/`, `mobile/ios/`
- Documentation: `specs/003-native-reels-mvp/`, `README.md`

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Create the Flutter project and platform configuration.

- [x] T001 Verify Flutter/Dart and Android SDK, then scaffold the Flutter project at `mobile/` with `flutter create --org com.localreel --project-name local_reels --platforms=android,ios mobile`
- [x] T002 Add `photo_manager`, `video_player`, and `sqflite` dependencies and the `flutter_lints` dev dependency in `mobile/pubspec.yaml`; set the Dart SDK constraint
- [x] T003 [P] Configure `mobile/analysis_options.yaml` with `flutter_lints` and project lints
- [x] T004 Propose the MINOR constitution amendment permitting a native offline adapter under parity contracts in `.specify/memory/constitution.md` and record the Sync Impact note; approved as v1.3.0 and recorded in `plan.md`
- [x] T005 [P] Add Android media permissions and remove `INTERNET` from the release manifest in `mobile/android/app/src/main/AndroidManifest.xml`; set minSdk 29, compile/target 36
- [x] T006 [P] Add `NSPhotoLibraryUsageDescription` and limited-library support to `mobile/ios/Runner/Info.plist`
- [x] T007 Create the theme tokens and `MaterialApp` shell in `mobile/lib/theme/app_theme.dart`, `mobile/lib/app.dart`, and `mobile/lib/main.dart`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Storage, models, and pure logic every story depends on.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [x] T008 Implement the SQLite open, version-1 schema, WAL, and migration guard in `mobile/lib/data/db/app_database.dart` and `mobile/lib/data/db/migrations.dart`
- [x] T009 [P] Define `MediaSource`, `MediaItem`, `WatchEvent`, and derived-stat models in `mobile/lib/data/media/media_source.dart` and `mobile/lib/data/media/media_item.dart`
- [x] T010 [P] Implement the injectable `Clock` and stable ID helpers in `mobile/lib/core/clock.dart` and `mobile/lib/core/ids.dart`
- [x] T011 Implement `SettingsStore` for source, order, and mute over the `settings` table in `mobile/lib/data/settings/settings_store.dart`
- [x] T012 Implement `MediaRepository` upsert, complete-scan availability, eligibility, flags, hidden list, and broken handling in `mobile/lib/data/media/media_repository.dart`
- [x] T013 Implement `WatchRepository` append-only inserts, ordered event reads, and 30-second session derivation in `mobile/lib/data/watch/watch_repository.dart`
- [x] T014 [P] Write discovery unit tests with the contract vectors, monotonicity, tie-break, and round rules in `mobile/test/services/selection_test.dart`
- [x] T015 Implement weighted/random ordering and round building in `mobile/lib/services/discovery/selection.dart`
- [x] T016 [P] Write watch-tracker unit tests for accrual gating, 5-second flush, pause/background flush, clamping, and the 30-second boundary in `mobile/test/services/watch_tracker_test.dart` and `mobile/test/services/watch_sessions_test.dart`
- [x] T017 Implement the accrual/flush state machine in `mobile/lib/services/watch/watch_tracker.dart`

**Checkpoint**: Schema, repositories, selection, and tracking are testable without a device.

---

## Phase 3: User Story 1 - Choose media and watch the reels feed (Priority: P1) 🎯 MVP

**Goal**: Permission, source choice, indexing, and a working full-screen feed.

**Independent Test**: On a clean install, grant access, choose a library, see the first
item full-screen, swipe exactly one item at a time, and confirm a video plays muted while
active.

### Tests for User Story 1

- [ ] T018 [P] [US1] Widget test for onboarding states (explanation, denied, empty albums) in `mobile/test/onboarding/onboarding_screen_test.dart`
- [x] T019 [P] [US1] Feed controller test for indexing batches, first-round build, and empty library in `mobile/test/features/feed_controller_test.dart`

### Implementation for User Story 1

- [x] T020 [US1] Implement the `photo_manager` adapter (permission, album list, paged assets, thumbnails, file access) in `mobile/lib/data/media/photo_manager_source.dart`
- [x] T021 [US1] Implement source selection, permission explanation, album picker, and progress UI in `mobile/lib/features/onboarding/onboarding_screen.dart`
- [x] T022 [US1] Implement indexing orchestration with first-batch publication and full-scan availability in `mobile/lib/data/media/media_indexer.dart`
- [x] T023 [US1] Implement the feed controller (eligible load, round, active item, hide/favorite hooks, rescan) in `mobile/lib/features/feed/feed_controller.dart`
- [x] T024 [US1] Implement the full-screen `PageView` feed with lifecycle and active-page handling in `mobile/lib/features/feed/feed_screen.dart`
- [x] T025 [US1] Implement the photo/video reel page with contain-fit media and a bounded controller pool in `mobile/lib/features/feed/widgets/reel_page.dart`
- [x] T026 [US1] Implement the feed chrome (brand, mute, favorite, hide, settings) in `mobile/lib/features/feed/widgets/feed_overlay.dart`
- [x] T027 [US1] Wire startup restore, source gate, and empty/error states in `mobile/lib/app.dart`

**Checkpoint**: US1 works end-to-end on a device with photos and videos.

---

## Phase 4: User Story 2 - Control playback and discovery order (Priority: P2)

**Goal**: Tap pause/resume, mute persistence, weighted/random order, endless rounds,
broken-item skip, and foreground rescan.

**Independent Test**: Pause/resume, toggle mute, switch order, restart, and confirm
preferences; finish a small library and confirm a new round without an immediate repeat.

### Tests for User Story 2

- [ ] T028 [P] [US2] Widget test for tap-to-pause, mute persistence, and order switch in `mobile/test/feed/feed_controls_test.dart`
- [x] T029 [P] [US2] Round-transition test for the no-immediate-repeat rule and single-item case in `mobile/test/services/selection_test.dart`

### Implementation for User Story 2

- [x] T030 [US2] Implement playback state, tap toggle, mute application, and rewind on page change in `mobile/lib/services/playback/playback_controller.dart` and `mobile/lib/features/feed/widgets/reel_page.dart`
- [x] T031 [US2] Implement order switching and new-round construction in `mobile/lib/features/feed/feed_controller.dart`
- [x] T032 [US2] Implement broken-media detection, persistence, and automatic skip in `mobile/lib/features/feed/feed_controller.dart` and `mobile/lib/data/media/media_repository.dart`
- [x] T033 [US2] Implement foreground rescan and next-round refresh in `mobile/lib/features/feed/feed_screen.dart`

**Checkpoint**: Playback controls and both discovery modes survive restarts.

---

## Phase 5: User Story 3 - Favorite and hide media (Priority: P3)

**Goal**: Persistent favorites, immediate hide, and a restore list.

**Independent Test**: Favorite an item and restart; hide another and confirm it leaves
the feed; restore it from settings.

### Tests for User Story 3

- [x] T034 [P] [US3] Repository test for favorite/hide persistence and eligibility in `mobile/test/data/repositories_test.dart`
- [ ] T035 [P] [US3] Widget test for the hidden list and restore action in `mobile/test/settings/hidden_screen_test.dart`

### Implementation for User Story 3

- [x] T036 [US3] Implement favorite toggle with immediate UI state in `mobile/lib/features/feed/feed_controller.dart` and `mobile/lib/features/feed/widgets/feed_overlay.dart`
- [x] T037 [US3] Implement hide-active with immediate removal from the round in `mobile/lib/features/feed/feed_controller.dart`
- [x] T038 [US3] Implement the hidden-items list and restore action in `mobile/lib/features/settings/hidden_screen.dart`
- [x] T039 [US3] Implement settings (source change, order, mute, hidden list, version) in `mobile/lib/features/settings/settings_screen.dart`

**Checkpoint**: All personalization flags persist across restarts and source changes.

---

## Phase 6: User Story 4 - Watch history is recorded on the device (Priority: P4)

**Goal**: Accrual only while playing, 5-second flushes, lifecycle flushes, and derived
views with a 30-second gap.

**Independent Test**: Watch for a known duration, pause, background, and force-quit;
confirm stored time within tolerance and a new view only after a 30-second gap.

### Tests for User Story 4

- [x] T040 [P] [US4] Integration-style tracker test for slide changes, backgrounding, and termination flush in `mobile/test/services/watch_tracker_test.dart` and `mobile/test/services/watch_sessions_test.dart`
- [x] T041 [P] [US4] Repository test for append-only events and retained history after a rescan in `mobile/test/data/repositories_test.dart`

### Implementation for User Story 4

- [x] T042 [US4] Wire the tracker to playback state, page changes, and the app lifecycle in `mobile/lib/features/feed/feed_screen.dart` and `mobile/lib/features/feed/feed_controller.dart`
- [x] T043 [US4] Feed derived views/watched time into weighted selection and keep raw events after media removal in `mobile/lib/data/watch/watch_repository.dart` and `mobile/lib/services/discovery/selection.dart`

**Checkpoint**: Watch data is trustworthy offline and ready for a future dashboard.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Accessibility, performance, documentation, and the APK.

- [x] T044 [P] Add semantic labels, 44×44 touch targets, and reduced-motion handling in `mobile/lib/features/feed/widgets/feed_overlay.dart` and `mobile/lib/theme/app_theme.dart`
- [ ] T045 [P] Add the device integration smoke test for permission, feed, and lifecycle in `mobile/integration_test/app_test.dart`
- [x] T046 Run `dart format`, `flutter analyze`, and `flutter test` in `mobile/` and fix all failures
- [x] T047 Build the release APK with `flutter build apk --release` and copy it to `dist/local-reels-0.1.0.apk`
- [x] T048 [P] Document mobile setup, build, install, and offline verification in `mobile/README.md` and `README.md`
- [ ] T049 Run the quickstart device checklist and record results in `specs/003-native-reels-mvp/quickstart.md`
- [x] T050 Commit the feature atomically on `003-native-reels-mvp` and confirm the APK path and SHA-256

### Deferred in this pass

T018, T028, and T035 are widget tests for screens whose behavior is already covered by
the controller, repository, and selection tests. T045 and T049 require a physical
Android device or emulator, which the build environment does not provide. They remain
open so the next pass can add them without redefining the MVP. The APK still builds and
the full non-device suite passes.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies.
- **Foundational (Phase 2)**: Depends on Setup; blocks every user story.
- **US1 (Phase 3)**: Depends on Phase 2. Delivers the first usable app.
- **US2 (Phase 4)**: Depends on US1 for the feed and page lifecycle.
- **US3 (Phase 5)**: Depends on US1 for the active item; independent of US2.
- **US4 (Phase 6)**: Depends on US1/US2 for playback state; independent of US3.
- **Polish (Phase 7)**: Depends on all stories and produces the APK.

### User Story Dependencies

- US1: foundation only.
- US2: integrates with US1 playback and round state.
- US3: integrates with US1 active item; does not require US2.
- US4: integrates with US1/US2 playback; does not require US3.

### Parallel Opportunities

- T003, T005, T006 are independent platform/config files.
- T009, T010, T014, T016 are independent model/test files.
- T018/T019, T028/T029, T034/T035, T040/T041 are independent test files.
- T044, T045, T048 are independent polish files.

---

## Parallel Example: User Story 1

```bash
# Tests first:
Task: "Widget test for onboarding states in mobile/test/onboarding/onboarding_screen_test.dart"
Task: "Feed controller test for indexing batches in mobile/test/features/feed_controller_test.dart"

# Independent implementation files:
Task: "Implement the photo_manager adapter in mobile/lib/data/media/photo_manager_source.dart"
Task: "Implement the reel page in mobile/lib/features/feed/widgets/reel_page.dart"
```

---

## Implementation Strategy

### MVP First

1. Complete Phase 1 and Phase 2.
2. Complete US1 (Phase 3).
3. Validate on a device: permission, source, first slide, swipe, muted autoplay.
4. Build an APK even if later stories are incomplete; US1 alone is installable.

### Incremental Delivery

1. Foundation → US1 → device smoke → APK.
2. US2 → playback/order validation → APK.
3. US3 → flags validation → APK.
4. US4 → watch validation → final APK.
5. Polish, full test gates, and the `dist/` artifact.

---

## Notes

- Tests are part of the deliverable because the constitution requires them.
- Commit after each logical group with Conventional Commits.
- The APK is a build artifact: keep it in `dist/` (gitignored), not in source control.
- The existing `frontend/`, `backend/`, and HTTP API must not change.

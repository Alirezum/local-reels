# Tasks: Mobile Audit Remediation

**Input**: Design documents from `/specs/009-mobile-audit-remediation/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: Included because the constitution requires automated coverage for every
behavior change. Each commit MUST pass formatting, analysis, and the full test
suite.

**Organization**: Tasks are grouped by user story and risk so each increment is
independently testable and committed atomically on the feature branch.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: US1..US6
- Every task names an exact file path

## Path Conventions

- Flutter app: `mobile/lib/`, `mobile/test/`, `mobile/android/`, `mobile/ios/`
- Documentation: `specs/009-mobile-audit-remediation/`, `mobile/README.md`, `README.md`

---

## Phase 1: Setup

- [x] T001 Create Spec Kit artifacts in `specs/009-mobile-audit-remediation/` (spec, plan, research, data-model, quickstart, contract, checklist, tasks)
- [x] T002 Commit the spec artifacts as `docs(specs): add 009 mobile audit remediation plan`

---

## Phase 2: User Story 1 - Playback failure attribution and recovery (Priority: P1)

**Goal**: Failures affect only the failing item, are reported once when active and
foregrounded, stale initialization never mutates/fails another page, and complete
rescans recover broken media while interrupted scans preserve the flag.

**Independent Test**: Pump/fake a `ReelPage` sequence for offscreen failure deferral,
stale init disposal, and keyed skip; verify `MediaIndexer` clears broken only on
complete scans.

### Implementation

- [x] T003 [US1] Add regression tests for keyed broken skip, stale/offscreen reel failure, and complete/interrupted scan recovery in `mobile/test/features/feed_controller_test.dart`, `mobile/test/features/reel_page_test.dart`, and `mobile/test/data/media_indexer_test.dart`
- [x] T004 [US1] Update `ReelPage` in `mobile/lib/features/feed/widgets/reel_page.dart` with init generation guards, deferred/keyed failure reporting, guarded player commands, and playback semantics/paused state
- [x] T005 [US1] Add keyed `markBrokenAndSkip([String? assetId])` to `mobile/lib/features/feed/feed_controller.dart` and `mobile/lib/features/batch/batch_controller.dart`, and pass failing item IDs from `mobile/lib/features/feed/feed_screen.dart` and `mobile/lib/features/batch/batch_screen.dart`
- [x] T006 [US1] Add `clearBrokenForSource` to `mobile/lib/data/media/media_repository.dart` and call it only after a complete scan in `mobile/lib/data/media/media_indexer.dart`
- [x] T007 [US1] Run format, analyze, and full tests; commit playback/rescan fixes

---

## Phase 3: User Story 2 - Local-only media and bounded thumbnails (Priority: P1)

**Goal**: Availability timeouts fail closed, file/thumbnail reads are bounded and
local-only, and thumbnails use a bounded LRU single-flight cache.

**Independent Test**: Unit-test `ThumbnailCache` bounds/LRU/single image; test
`PhotoManagerSource` with injected loaders for timeout/unavailable/single-flight/
invalidation; verify size limits.

### Implementation

- [x] T008 [US2] Add `mobile/lib/data/media/thumbnail_cache.dart` with 80-entry/32 MiB LRU `ThumbnailCache` and tests in `mobile/test/data/thumbnail_cache_test.dart`
- [x] T009 [US2] Update `mobile/lib/data/media/photo_manager_source.dart` with fail-closed availability timeout, bounded file/thumbnail timeouts, local-availability gating for thumbnails, single-flight deduplication, injectable fetch hooks, and invalidation generation; add tests in `mobile/test/data/photo_manager_source_test.dart`
- [x] T010 [US2] Run format, analyze, and full tests; commit media-source and thumbnail cache fixes

---

## Phase 4: User Story 3 - Permissions, lifecycle, and rescan queue (Priority: P1)

**Goal**: Onboarding/gate refresh permission without prompting on resume; root
verifies permission on resume, gates revoked access, preserves data, and queues
serialized rescans; feed no longer rescans on resume.

### Implementation

- [x] T011 [US3] Add lifecycle tests for onboarding/gate refresh and app permission/rescan behavior in `mobile/test/features/onboarding_screen_test.dart` and `mobile/test/features/app_lifecycle_test.dart` (with injectable dependencies in `LocalReelsApp` if needed)
- [x] T012 [US3] Add lifecycle observers and refresh guards to `OnboardingScreen` and `PermissionGateScreen` in `mobile/lib/features/onboarding/onboarding_screen.dart`
- [x] T013 [US3] Add root lifecycle permission verification and serialized rescan queue in `mobile/lib/app.dart`; remove unconditional resume rescan from `mobile/lib/features/feed/feed_screen.dart`
- [x] T014 [US3] Run format, analyze, and full tests; commit lifecycle and rescan fixes

---

## Phase 5: User Story 4 - Feed filters, load guards, and truthful folder copy (Priority: P2)

**Goal**: Rapid filter changes serialize correctly, stale loads cannot publish, and
subfolder wording only appears for folders with nested descendants.

### Implementation

- [x] T015 [US4] Add controller tests for filter ordering/stale-load rejection and fake folder options in `mobile/test/features/feed_filters_test.dart`, and update UI tests in `mobile/test/features/filter_sheet_test.dart`
- [x] T016 [US4] Add nested-folder metadata (`FolderOption.includesSubfolders`, folder summary/group metadata) in `mobile/lib/core/folder_paths.dart`, `mobile/lib/data/media/feed_filter.dart`, `mobile/lib/data/media/folder_sources.dart`, and `mobile/lib/data/media/photo_manager_source.dart`
- [x] T017 [US4] Add filter mutation queue and load-version guards to `mobile/lib/features/feed/feed_controller.dart`, and conditional subfolder copy in `mobile/lib/features/feed/widgets/filter_sheet.dart` and `mobile/lib/features/onboarding/onboarding_screen.dart`
- [x] T018 [US4] Run format, analyze, and full tests; commit filter/load/wording fixes

---

## Phase 6: User Story 5 - Batch, dashboard, and hidden items (Priority: P2)

**Goal**: Batch writes guard and surface errors, roll over by day, rebuild once and
format durations with hours; dashboard metrics unique with visible refresh error;
hidden thumbnails stable and restore errors visible.

### Implementation

- [x] T019 [US5] Add guarded-action/rollback/keyed-skip/day-rollover tests to `mobile/test/features/batch_controller_test.dart` and update/add screen tests in `mobile/test/features/batch_screen_test.dart`
- [x] T020 [US5] Update `mobile/lib/features/batch/batch_controller.dart` with busy-guarded favorite/hide/broken actions, error rollback, load-version guards, and `checkDayRollover()`
- [x] T021 [US5] Update `mobile/lib/features/batch/batch_screen.dart` to use one listener mechanism, call `checkDayRollover()` on resume/timer, disable busy action buttons, and use shared `formatClock`; update `mobile/lib/features/feed/widgets/feed_overlay.dart` duration formatting
- [x] T022 [US5] Add dashboard duplicate-metric/refresh-error tests in `mobile/test/features/dashboard_screen_test.dart`; update `mobile/lib/features/dashboard/dashboard_screen.dart` to show four unique metrics and a visible error/retry banner over retained stats
- [x] T023 [US5] Add hidden thumbnail-count/restore-error tests in `mobile/test/features/hidden_screen_test.dart`; update `mobile/lib/features/settings/hidden_screen.dart` with stateful cached thumbnail future and guarded restore error feedback
- [x] T024 [US5] Run format, analyze, and full tests; commit batch, dashboard, and hidden fixes

---

## Phase 7: User Story 6 - Accessibility, privacy sheet, and launch surfaces (Priority: P3)

**Goal**: Feed semantics expose accurate state/action, privacy sheet scrolls without
overflow, and Android/iOS launch surfaces are dark `#0C0B0A`.

### Implementation

- [x] T025 [US6] Add privacy-sheet small-screen/large-text test to `mobile/test/features/onboarding_screen_test.dart` and make the sheet height-bounded/scrollable in `mobile/lib/features/onboarding/onboarding_screen.dart`
- [x] T026 [US6] Add static launch-surface tests in `mobile/test/assets/launch_surface_test.dart`; update `mobile/android/app/src/main/res/values/colors.xml`, `values/styles.xml`, `values-night/styles.xml`, `drawable/launch_background.xml`, `drawable-v21/launch_background.xml`, and `mobile/ios/Runner/Base.lproj/LaunchScreen.storyboard`
- [x] T027 [US6] Add semantic-state/tap-action tests for `ReelPage` (video semantics where possible, photo inertness) and verify existing feed semantics tests; update `mobile/lib/features/feed/widgets/reel_page.dart` if not already complete
- [x] T028 [US6] Run format, analyze, and full tests; commit accessibility/privacy/launch fixes

---

## Phase 8: Polish and delivery

- [x] T029 Update `mobile/README.md`, root `README.md` if behavior changed, and record validation in `specs/009-mobile-audit-remediation/tasks.md`
- [x] T030 Run final `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze --no-pub`, and full `flutter test --no-pub`; verify release manifest has no `INTERNET`
- [x] T031 Commit docs, review branch diff and atomic commits, merge locally to `main`, and leave push to the user

---

## Dependencies & Execution Order

- T001–T002 start the feature.
- T003–T007 deliver playback failure attribution and rescan recovery.
- T008–T010 deliver media-source/thumbnail bounds.
- T011–T014 deliver permissions/lifecycle/rescan queue.
- T015–T018 deliver filter serialization/version guards/wording.
- T019–T024 deliver batch/dashboard/hidden fixes.
- T025–T028 deliver semantics/privacy/launch fixes.
- T029–T031 are final docs/validation/local merge gates.

## Implementation Strategy

Follow the task order; each phase ends with formatting, analysis, full tests, and
an atomic Conventional Commit. Do not push. Device-only checks stay documented in
quickstart.md and are reported as pending manual verification.

## Validation Record

- Branch `009-mobile-audit-remediation` (base `7f58629`) contains one atomic
  Conventional Commit per story plus the spec and docs commits; it is merged locally
  into `main` and left unpushed.
- `cd mobile && dart format --output=none --set-exit-if-changed lib test` — clean
  (85 files).
- `flutter analyze --no-pub` — no issues.
- `flutter test --no-pub` — 234 tests passed.
- `test/assets/launch_surface_test.dart` verifies Android light/night launch
  resources and the iOS storyboard use `#0C0B0A`, and that the main
  `AndroidManifest.xml` has no `android.permission.INTERNET` permission.
- Residual limitation: `photo_manager` 3.12.0's iOS retrieval path may internally
  allow network access for iCloud assets; Dart-side local availability gating,
  bounded timeouts, and the bounded thumbnail cache are the enforceable local-only
  boundary.
- Device-only checks in `quickstart.md` (real iCloud-only assets, settings permission
  round-trips, foreground rescan serialization, corrupt-video recovery, TalkBack
  semantics, hardware/gesture Back, launch surfaces, 2x privacy sheet, hidden
  restore/thumbnail, real seeking, and midnight batch rollover) remain pending manual
  verification.
- Follow-up release delivery: app version bumped to `0.8.0+8`, and a new release APK
  built at `dist/local-reels-0.8.0.apk` (SHA-256
  `eb696224959124930348d354451262c1f3b057043d16c170163b8d5be06899e0`) without replacing
  `dist/local-reels-0.7.0.apk`. `aapt2` verifies version `0.8.0` / code `8`, minSdk 29,
  targetSdk 36, and no `android.permission.INTERNET` permission.

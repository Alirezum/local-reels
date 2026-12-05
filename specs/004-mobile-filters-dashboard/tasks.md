# Tasks: Mobile Feed Filters and Watch Dashboard

**Input**: Design documents from `/specs/004-mobile-filters-dashboard/`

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
- Platform shells: `mobile/android/`, `mobile/ios/`
- Documentation: `specs/004-mobile-filters-dashboard/`, `mobile/README.md`, `README.md`

---

## Phase 1: Setup

**Purpose**: Branch, version, and shared pure helpers.

- [x] T001 Create `004-mobile-filters-dashboard` and the Spec Kit artifacts in `specs/004-mobile-filters-dashboard/`
- [x] T002 Bump the app version to `0.2.0+2` in `mobile/pubspec.yaml` and `mobile/lib/core/app_info.dart`
- [x] T003 [P] Implement folder normalization and recursive matching in `mobile/lib/core/folder_paths.dart`
- [x] T004 [P] Write folder vectors and negative-prefix tests in `mobile/test/core/folder_paths_test.dart`
- [x] T005 [P] Implement watch-duration formatting in `mobile/lib/core/format.dart` and tests in `mobile/test/core/format_test.dart`

---

## Phase 2: Foundational

**Purpose**: Data access and aggregation every story depends on.

- [x] T006 Extend `MediaSource` with `SourceKind.folder`, folder factory, label, and settings round-trip in `mobile/lib/data/media/media_source.dart`
- [x] T007 [P] Extend `mobile/test/data/repositories_test.dart` with folder source serialization and filter preference round-trips
- [x] T008 Add folder and favorites preference persistence to `mobile/lib/data/settings/settings_store.dart`
- [x] T009 Add `allItems()` to `mobile/lib/data/media/media_repository.dart` for dashboard names
- [x] T010 Add ordered `allEvents()` to `mobile/lib/data/watch/watch_repository.dart`
- [x] T011 Implement the pure dashboard aggregator in `mobile/lib/services/stats/dashboard_stats.dart`
- [x] T012 [P] Write the contract vector and boundary tests in `mobile/test/services/dashboard_stats_test.dart`
- [x] T013 Implement `DashboardController` with range/grouping/load/refresh in `mobile/lib/features/dashboard/dashboard_controller.dart`
- [x] T014 [P] Write controller tests for ranges, grouping, empty history, and errors in `mobile/test/features/dashboard_controller_test.dart`

**Checkpoint**: Folder identity, persistence, and dashboard math are testable without a device.

---

## Phase 3: User Story 1 - Filter the feed by folder and favorites (Priority: P1) 🎯 MVP

**Goal**: Multi-select top-level folders (including nested subfolders) and favorites-only,
persisted and combined with discovery order.

**Independent Test**: Seed media in two folders under `DCIM`, select `DCIM`, enable
favorites-only, verify only favorited descendants appear, restart, and clear.

### Tests for User Story 1

- [x] T015 [P] [US1] Controller tests for recursive matching, combination, persistence, empty match, and favorite removal in `mobile/test/features/feed_filters_test.dart`

### Implementation for User Story 1

- [x] T016 [US1] Add folder/favorites state, folder counts, filtered empty flag, and load filtering to `mobile/lib/features/feed/feed_controller.dart`
- [x] T017 [US1] Add `toggleFolder`, `setFavoritesOnly`, and `clearFilters` with persistence and current-item preservation in `mobile/lib/features/feed/feed_controller.dart`
- [x] T018 [US1] Implement the filter sheet (folders, counts, favorites, clear) in `mobile/lib/features/feed/widgets/filter_sheet.dart`
- [x] T019 [US1] Add the filter button and active-filter chip to `mobile/lib/features/feed/widgets/feed_overlay.dart`
- [x] T020 [US1] Wire the filter sheet, active state, and "no matches" empty state in `mobile/lib/features/feed/feed_screen.dart`
- [x] T021 [US1] Add a feed-filter entry to `mobile/lib/features/settings/settings_screen.dart`
- [x] T022 [US1] Load saved filters when creating the feed in `mobile/lib/app.dart`

**Checkpoint**: Filters work end-to-end and survive a restart.

---

## Phase 4: User Story 2 - Choose a folder source that includes subfolders (Priority: P2)

**Goal**: Android source picker groups buckets into top-level folders with recursive
counts; indexing pages across all descendant buckets. iOS keeps albums.

**Independent Test**: Build a parent folder with a nested folder, pick the parent, and
verify the count and feed include both.

### Tests for User Story 2

- [x] T023 [P] [US2] Tests for source-option grouping, recursive counts, and folder source labels in `mobile/test/data/folder_sources_test.dart`

### Implementation for User Story 2

- [x] T024 [US2] Implement `MediaSourceOption`/folder grouping helpers and virtual page planning in `mobile/lib/data/media/folder_sources.dart`
- [x] T025 [US2] Extend `PhotoManagerSource` with folder options, cached bucket resolution, virtual paging, and cache invalidation in `mobile/lib/data/media/photo_manager_source.dart`
- [x] T026 [US2] Update the onboarding source list, labels, and selection for folders vs albums in `mobile/lib/features/onboarding/onboarding_screen.dart`
- [x] T027 [US2] Invalidate the source cache before each index run in `mobile/lib/data/media/media_indexer.dart` or `mobile/lib/app.dart`
- [x] T028 [US2] Update the source subtitle in `mobile/lib/features/settings/settings_screen.dart`

**Checkpoint**: A parent-folder source indexes nested media on Android; iOS remains album-based.

---

## Phase 5: User Story 3 - Review watch history in a dashboard (Priority: P3)

**Goal**: Offline dashboard with summary cards, 7/30/90 activity, daily/weekly charts,
top ten, and folder breakdown.

**Independent Test**: Seed the contract events, open the dashboard, switch ranges and
grouping, and compare every value with the contract.

### Tests for User Story 3

- [x] T029 [P] [US3] Widget tests for dashboard loading, empty, loaded, and range/grouping controls in `mobile/test/features/dashboard_screen_test.dart`

### Implementation for User Story 3

- [x] T030 [US3] Implement the summary stat card in `mobile/lib/features/dashboard/widgets/stat_card.dart`
- [x] T031 [US3] Implement the activity bar chart with daily/weekly data and semantics in `mobile/lib/features/dashboard/widgets/activity_chart.dart`
- [x] T032 [US3] Implement the folder doughnut and legend in `mobile/lib/features/dashboard/widgets/folder_chart.dart`
- [x] T033 [US3] Implement the dashboard screen (summary, range, charts, top list, tables, empty/error) in `mobile/lib/features/dashboard/dashboard_screen.dart`
- [x] T034 [US3] Add dashboard navigation from the feed overlay in `mobile/lib/features/feed/widgets/feed_overlay.dart` and `mobile/lib/features/feed/feed_screen.dart`
- [x] T035 [US3] Add a dashboard tile and dependency plumbing in `mobile/lib/features/settings/settings_screen.dart`

**Checkpoint**: Dashboard values match the contract and the screen is usable offline.

---

## Phase 6: Polish & Delivery

- [x] T036 Add semantic labels, touch targets, and accessible chart alternatives across `mobile/lib/features/dashboard/` and `mobile/lib/features/feed/widgets/filter_sheet.dart`
- [x] T037 Run `dart format`, `flutter analyze`, and `flutter test` in `mobile/` and fix all failures
- [x] T038 Build the release APK and copy it to `dist/local-reels-0.2.0.apk`; confirm the SHA-256
- [x] T039 Update `mobile/README.md` and `README.md` with filters, folder sources, dashboard, and the new APK
- [x] T040 Record the manual device checklist in `specs/004-mobile-filters-dashboard/quickstart.md`
- [x] T041 Commit the feature atomically on `004-mobile-filters-dashboard`
- [x] T042 Confirm no `INTERNET` permission and deliver the APK path and hash

---

## Dependencies & Execution Order

- Phase 1 helpers are independent and can run in parallel.
- Phase 2 depends on Phase 1; T006/T008/T009/T010/T011/T013 can be split across files.
- US1 depends on T003, T006, T008, and T016.
- US2 depends on T003, T006, T024, and T025; independent of US1 UI.
- US3 depends on T005, T009, T010, T011, T013; independent of US1/US2.
- Polish depends on all stories.

## Parallel Opportunities

- T003/T005 and their tests.
- T009/T010/T011 and their tests.
- T018/T019/T020 UI work after controller state exists.
- T030/T031/T032 chart widgets after the data model exists.

## Implementation Strategy

1. Helpers and persistence → filter MVP → APK checkpoint.
2. Folder source → rescan validation.
3. Dashboard → range/grouping validation → final APK.

---

## Notes

- No schema migration: filters are settings keys; dashboard values are derived.
- No new package: charts use `CustomPainter`.
- The web app, backend, and HTTP API must not change.
- The APK stays in `dist/` and is gitignored.

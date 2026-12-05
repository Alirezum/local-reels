# Implementation Plan: Mobile Daily Batch

**Branch**: `005-mobile-daily-batch` | **Date**: 2026-12-05 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/005-mobile-daily-batch/spec.md`

## Summary

Add an offline daily batch mode to the Flutter client. A date-keyed SQLite record
stores a randomly selected, ordered subset of eligible media plus the requested size
and optional top-level folder. The mobile feature mirrors the web batch lifecycle
(setup, continue previous, feed, add random, remove, empty) while staying read-only:
file moves are excluded and the stored order is rendered deterministically.

Implementation is split into:

1. Pure selection and date helpers.
2. A schema-2 `daily_batches` table, repository, and persisted setup defaults.
3. A `BatchController` for phases, hydration, stable order, and actions.
4. A `BatchScreen` with setup/choice/feed/empty states, watch tracking, and navigation
   from the feed and Settings.
5. Version, docs, tests, and a new release APK.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50.1

**Primary Dependencies**: `photo_manager` 3.12, `sqflite` 2.4, `video_player` 2.14,
`material_ui`; no new package

**Storage**: On-device SQLite, schema version 2. New `daily_batches` table and two
`settings` keys for last-used size/folder.

**Testing**: `flutter test` with `sqflite_common_ffi`; pure unit tests for selection,
date keys, repository, migration, and controller; widget tests for setup/choice states.

**Target Platform**: Android 10+ (minSdk 29, target 36); Flutter code remains portable
to iOS.

**Project Type**: Mobile app adapter inside a web/backend monorepo.

**Performance Goals**: Hydrate one batch from the existing eligible list; no new
directory scans or file reads. Writes touch one row.

**Constraints**: Offline, no `INTERNET`, read-only media, no web/backend/API changes,
stored order must not change on reload, one random selection implementation.

**Scale/Scope**: Normal personal libraries; one batch row per day with at most 500
stored IDs.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- Local-first/privacy: PASS. No network, accounts, telemetry, or external calls.
- Filesystem containment: PASS. No media writes; only the private SQLite database is
  written. File move/rename/delete stays out of scope.
- Accurate analytics/durability/stable selection: PASS. Batch IDs and order persist;
  rendering does not reshuffle. Selection is a pure helper with injectable `Random`.
  Watch sessions continue through the existing tracker.
- Explicit contracts/shared core: PASS. Repository and pure selection form an
  UI-independent core; the Flutter screen is a thin adapter. The web/API contract is
  untouched.
- Test-first quality/simplicity: PASS. Tests cover selection, migration, defaults,
  controller transitions, and setup UI. No new dependency.
- Native offline adapter: PASS. Release manifest remains without `INTERNET`; media is
  read-only; state stays in private SQLite.

## Project Structure

### Documentation (this feature)

```text
specs/005-mobile-daily-batch/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── checklists/
│   └── requirements.md
├── contracts/
│   ├── batch-selection.md
│   └── batch-storage.md
└── tasks.md
```

### Source Code (repository root)

```text
mobile/lib/
├── core/
│   ├── app_info.dart              # version 0.3.0 (3)
│   └── dates.dart                 # local YYYY-MM-DD key
├── data/
│   ├── batch/
│   │   ├── daily_batch.dart       # immutable row model
│   │   └── batch_repository.dart  # today/previous/save
│   ├── db/app_database.dart       # schema 2 + migration
│   └── settings/settings_store.dart
├── services/batch/
│   └── batch_selection.dart       # pure pick/add helpers
└── features/batch/
    ├── batch_controller.dart
    └── batch_screen.dart

mobile/test/
├── core/dates_test.dart
├── data/batch_repository_test.dart
├── data/migration_test.dart
├── services/batch_selection_test.dart
└── features/batch_controller_test.dart
```

## Phase 0: Research

See [research.md](./research.md). Decisions: stable stored order, local date keys,
schema migration in place, pure selection helper, no file moves, shared folder matching.

## Phase 1: Design

See [data-model.md](./data-model.md) and [contracts/](./contracts/). The controller
hydrates stored IDs against `MediaRepository.eligible(sourceId)` and applies the
stored folder with `matchesFolder`; missing/hidden/broken IDs are dropped from the
visible queue but retained in the record.

## Phase 2: Implementation Strategy

1. Pure date/selection helpers + tests.
2. Schema migration, batch model/repository, settings defaults + tests.
3. BatchController phases/actions + tests.
4. BatchScreen and navigation + widget tests.
5. Version/docs, full verification, APK, atomic commits.

## Post-Design Constitution Check

PASS. The design adds no permissions, keeps media read-only, persists stable order,
and isolates random selection behind a tested service. Recorded deviation from the web
UI (no per-render shuffle, no file move) is required by the constitution's native
adapter and stable-batch rules.

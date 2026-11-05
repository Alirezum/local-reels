---
description: "Task list for service layer extraction"
---

# Tasks: Service Layer Extraction

**Input**: Design documents from `/specs/001-service-layer-extraction/`

**Prerequisites**: `plan.md` (required), `spec.md` (required for user stories), `research.md`, `data-model.md`, `contracts/`

**Tests**: Included because SC-006 requires every extracted service module to have automated tests that run without an HTTP server. Existing integration tests in `tests/` MUST remain unmodified.

**Organization**: Tasks are grouped by user story so each story can be implemented, tested, and validated independently.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Backend application: `backend/app/`
- Backend tests: `tests/`
- Frontend: `frontend/`
- Feature docs: `specs/001-service-layer-extraction/`

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Create the service package and capture the pre-refactor baseline.

- [X] T001 Create the `backend/app/services/` package with `backend/app/services/__init__.py` and a short package docstring.
- [X] T002 [P] Create `backend/app/services/errors.py` defining `ServiceError`, `NotFoundError`, `InvalidInputError`, and `ConflictError` per `specs/001-service-layer-extraction/contracts/service-layer.md`.
- [X] T003 [P] Capture the pre-refactor baseline per `specs/001-service-layer-extraction/quickstart.md`: run `uv run pytest tests/ -q`, run `uv run ruff check .`, and save the OpenAPI schema to `/tmp/openapi-before.json`; record the baseline results for later comparison.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Shared infrastructure that MUST be complete before service extraction begins.

**CRITICAL**: No user story work can begin until this phase is complete.

- [X] T004 Refactor `backend/app/scan.py` so `sync_directory` accepts an `aiosqlite.Connection` plus optional `video_dir` and returns `Path`; remove the FastAPI type dependency and update the current call sites in `backend/app/main.py`, `backend/app/videos.py`, `backend/app/batch.py`, and `backend/app/config_api.py` to pass `conn` and set `app.state.video_dir` from the returned path.
- [X] T005 Register a `ServiceError` exception handler in `backend/app/main.py` mapping `NotFoundError` to 404, `InvalidInputError` to 400, and `ConflictError` to 409 with the existing `{"detail": str(error)}` body; leave Pydantic validation at 422.
- [X] T006 [P] Add `tests/unit/services/conftest.py` with an async `conn` fixture that opens a temporary `aiosqlite` database, calls `backend.app.db.init_schema`, sets `row_factory`, and closes after each test; add helpers for inserting videos, watch events, flags, and batches without starting HTTP.

**Checkpoint**: Foundation ready. Service modules and tests can now be added in parallel.

---

## Phase 3: User Story 1 - Existing API Consumers See No Change (Priority: P1) - MVP

**Goal**: Extract all route business logic into UI-agnostic services and wire thin HTTP adapters while preserving every existing endpoint, payload, status code, error detail, header, and integration test.

**Independent Test**: Run `uv run pytest tests/ -q` without modifying any existing test and compare `/tmp/openapi-after.json` with `/tmp/openapi-before.json`; all existing tests pass and the schemas are identical.

### Tests for User Story 1

> **NOTE: Write these service tests FIRST against `contracts/service-layer.md` and `data-model.md`; they MUST fail before T016-T023 are implemented.**

- [X] T007 [P] [US1] Add catalog service tests in `tests/unit/services/test_catalog_service.py` covering `fetch_videos`, folder filters including `(root)`, favorites, blocked exclusion, `list_folders` empty-directory inclusion and `(root)` ordering, and delegation of weighted/random selection to `backend/app/weights.py`.
- [X] T008 [P] [US1] Add watch service tests in `tests/unit/services/test_watch_service.py` covering `NotFoundError("Unknown video_id")`, clamping with `0 <= duration_watched <= 3600`, appended-only `watch_events` persistence, and commit behavior.
- [X] T009 [P] [US1] Add stats service tests in `tests/unit/services/test_stats_service.py` covering the unchanged 30-second `SESSIONS_CTE`, `summary`, `top_videos`, `daily(conn, days, start)` zero-filling with a supplied UTC start, and `folders(conn, days, start)` ordering.
- [X] T010 [P] [US1] Add flags service tests in `tests/unit/services/test_flags_service.py` covering partial updates preserving unset fields, `InvalidInputError("Nothing to update")`, `NotFoundError("Unknown video_id")`, and `list_blocked` returning visible blocked rows ordered by relpath.
- [X] T011 [P] [US1] Add config service tests in `tests/unit/services/test_config_service.py` covering `get_config`, valid `update_config` persistence and index sync, and invalid candidates raising `InvalidInputError(f"Not a valid directory: {candidate}")` while leaving the previous setting and library intact; monkeypatch `scan.probe_duration` to avoid ffprobe.
- [X] T012 [P] [US1] Add batch service tests in `tests/unit/services/test_batch_service.py` covering `get_batch`, `get_previous`, `new_batch` with `YYYY-MM-DD`, `1..500` clamped to library size and optional folder normalized to `None`, `continue_batch`, `add_random`, `remove_from_batch`, `replace_in_batch`, stored-order rendering, and unresolved IDs filtered at render.
- [X] T013 [P] [US1] Add move service tests in `tests/unit/services/test_move_service.py` covering `NotFoundError("Unknown video_id")`, folder names with no `..`, `/`, `\`, or leading `.`, target parent must exist and be inside the media root, existing target is a conflict, duplicate-path conflict, successful remap of watch events/flags/batches, and created_at preservation.
- [X] T014 [P] [US1] Add media service tests in `tests/unit/services/test_media_service.py` covering resolved path must be inside the media root and a regular file, symlink containment, all existing `_parse_range` cases, malformed range `ValueError`, and bounded 1 MiB `file_iter` chunks.
- [X] T015 [US1] Run `uv run pytest tests/unit/services -q` and confirm the new service tests fail because the service modules do not exist yet; do not change production code in this task.

### Implementation for User Story 1

No new models are required: `backend/app/schemas.py` and the persisted schema in `backend/app/db.py` remain unchanged.

- [X] T016 [P] [US1] Implement `backend/app/services/stats_service.py` with `VIEW_GAP_SECONDS = 30`, `SESSIONS_CTE`, `FOLDER_EXPR`, `summary`, `top_videos`, `daily(conn, days, start)`, and `folders(conn, days, start)` per `specs/001-service-layer-extraction/contracts/service-layer.md`.
- [X] T017 [P] [US1] Implement `backend/app/services/media_service.py` with `resolve_media_path`, `parse_range`, and `file_iter` using 1 MiB chunks per contract; do not import FastAPI or construct HTTP responses.
- [X] T018 [P] [US1] Implement `backend/app/services/watch_service.py` with `record_watch(conn, payload)` raising `NotFoundError("Unknown video_id")`, clamping to `0 <= duration_watched <= 3600`, inserting one appended event, and committing.
- [X] T019 [P] [US1] Implement `backend/app/services/flags_service.py` with `set_flags` and `list_blocked`, preserving partial updates, exact error details, and the rule that blocked videos are excluded from feeds/folder counts but retained for unblocking.
- [X] T020 [P] [US1] Implement `backend/app/services/config_service.py` with `get_config` and `update_config`, using `resolve_path` and `scan.sync_directory`; invalid directories raise `InvalidInputError(f"Not a valid directory: {candidate}")` and leave the previous setting and library intact.
- [X] T021 [P] [US1] Implement `backend/app/services/catalog_service.py` with `fetch_videos`, `list_videos`, `random_videos`, `list_folders`, and `top_folder`, moving SQL/filtering/folder-count logic from `backend/app/videos.py` and delegating weighted selection to `backend/app/weights.py`.
- [X] T022 [US1] Implement `backend/app/services/batch_service.py` with `get_batch`, `get_previous`, `new_batch`, `continue_batch`, `add_random`, `remove_from_batch`, and `replace_in_batch`, reusing `catalog_service.fetch_videos`; preserve stored ID order, `YYYY-MM-DD`, `1..500` clamping, folder normalization, and exact error details.
- [X] T023 [P] [US1] Implement `backend/app/services/move_service.py` with `move_video`, moving target validation, file move, ID remap, watch/flags/batch remapping, and transactional commit from `backend/app/move.py`; preserve containment, conflict, and created_at behavior.
- [X] T024 [US1] Update `backend/app/weights.py` to import `SESSIONS_CTE` from `backend/app/services/stats_service.py` instead of `backend/app/stats.py`; keep the selection implementation unchanged.
- [X] T025 [P] [US1] Refactor `backend/app/videos.py` into a thin router over `backend/app/services/catalog_service.py`; keep `router`, endpoint paths, query validation, `sync_directory(conn)`, and compatibility re-exports `ROOT_FOLDER`, `top_folder`, `fetch_videos`, `fetch_view_weights`, and `weighted_sample_without_replacement`.
- [X] T026 [P] [US1] Refactor `backend/app/watch.py` into a thin router over `backend/app/services/watch_service.py`; keep `POST /api/watch` and the `{"ok": true}` response unchanged.
- [X] T027 [P] [US1] Refactor `backend/app/stats.py` into a thin router over `backend/app/services/stats_service.py`; keep the `datetime`/`date` names and compute/pass the UTC window start so the `tests/test_watch_stats.py` monkeypatch remains effective.
- [X] T028 [P] [US1] Refactor `backend/app/flags.py` into a thin router over `backend/app/services/flags_service.py`; keep both endpoint paths and response shapes unchanged.
- [X] T029 [P] [US1] Refactor `backend/app/config_api.py` into a thin router over `backend/app/services/config_service.py`; set `request.app.state.video_dir` from the returned path on update and keep the current error body.
- [X] T030 [P] [US1] Refactor `backend/app/batch.py` into a thin router over `backend/app/services/batch_service.py`; keep `YYYY-MM-DD` path validation, `sync_directory(conn)` behavior, and all endpoint paths unchanged.
- [X] T031 [P] [US1] Refactor `backend/app/move.py` into a thin router over `backend/app/services/move_service.py`; keep `POST /api/videos/move` and the `{"id": ..., "relpath": ...}` response unchanged.
- [X] T032 [P] [US1] Refactor `backend/app/media.py` into a thin response layer over `backend/app/services/media_service.py`; re-export `_parse_range` and keep `FileResponse`, `StreamingResponse`, 416 headers, `Content-Range`, and `Accept-Ranges` behavior unchanged.
- [X] T033 [US1] Run `uv run pytest tests/ -q` with the existing tests unmodified and fix regressions; do not edit assertions in `tests/test_api.py`, `tests/test_batch.py`, `tests/test_config.py`, `tests/test_lifecycle.py`, `tests/test_media.py`, `tests/test_move.py`, `tests/test_scan.py`, or `tests/test_watch_stats.py`.

**Checkpoint**: User Story 1 is complete. All existing API behavior is preserved, and the service modules are covered by HTTP-free tests.

---

## Phase 4: User Story 2 - Maintainers Change Business Rules in One Place (Priority: P2)

**Goal**: Confirm the HTTP boundary is thin and every shared business rule lives in exactly one service module.

**Independent Test**: Import and call the service modules directly from `tests/unit/services/` without starting an HTTP server; audit every route module and confirm it contains no SQL, selection, batch mutation, move remapping, or statistics logic.

### Tests for User Story 2

- [X] T034 [P] [US2] Add `tests/unit/services/test_service_boundaries.py` importing every module in `backend/app/services/` and asserting none imports `fastapi`, `starlette`, `Request`, or `Response`; also assert the compatibility exports in `backend/app/videos.py` and `backend/app/media.py` still exist.

### Implementation for User Story 2

- [X] T035 [US2] Audit `backend/app/videos.py`, `backend/app/watch.py`, `backend/app/stats.py`, `backend/app/flags.py`, `backend/app/config_api.py`, `backend/app/batch.py`, `backend/app/move.py`, and `backend/app/media.py`; move any remaining SQL, selection, batch mutation, move remapping, or statistics logic into the owning service and keep only validation, delegation, and response mapping at the boundary.
- [X] T036 [US2] Verify shared logic is single-sourced: `backend/app/weights.py` is the only selection implementation, `backend/app/services/stats_service.py` owns `SESSIONS_CTE`/`FOLDER_EXPR`, `backend/app/services/batch_service.py` reuses `catalog_service.fetch_videos`, and `backend/app/services/move_service.py` owns batch remapping; remove duplicate helpers.
- [X] T037 [US2] Run `uv run pytest tests/unit/services -q` and `uv run pytest tests/ -q`; fix failures without weakening or skipping existing assertions.

**Checkpoint**: User Stories 1 and 2 are both satisfied: contracts are preserved and business rules are centralized.

---

## Phase 5: User Story 3 - The Refactor Stays Safe and Reversible (Priority: P3)

**Goal**: Prove the refactor adds no runtime dependencies, schema changes, migrations, frontend changes, or user-visible behavior changes.

**Independent Test**: Run the complete existing quality gates, diff dependency and schema manifests, and compare the public OpenAPI schema before and after.

### Tests for User Story 3

- [X] T038 [P] [US3] Capture the post-refactor OpenAPI schema to `/tmp/openapi-after.json` per `specs/001-service-layer-extraction/quickstart.md` and diff it against `/tmp/openapi-before.json`; require zero differences and fix any drift.
- [X] T039 [P] [US3] Verify no dependency or schema drift with `git diff -- pyproject.toml uv.lock backend/app/db.py frontend/package.json frontend/package-lock.json`; confirm no new runtime dependencies, schema changes, or migrations.
- [X] T040 [P] [US3] Verify the frontend contract is unchanged by running `npm test` and `npm run build` in `frontend/` and confirming no files under `frontend/src/` changed.
- [X] T041 [US3] Run the full quality gates: `uv run pytest tests/ -q`, `uv run ruff check .`, and frontend `npm test` plus `npm run build`; fix all failures.
- [X] T042 [US3] Execute the manual smoke checks in `specs/001-service-layer-extraction/quickstart.md` for listing, random, folders, watch/stats, flags, config, batch, move, and media range; confirm no user-visible changes.

**Checkpoint**: All three user stories are satisfied and the refactor is safe to deliver.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final cleanup and verification across all stories.

- [X] T043 [P] Remove unused imports, duplicate helpers, and dead code across `backend/app/` and `tests/`; run `uv run ruff check .`.
- [X] T044 [P] Verify service modules remain UI-agnostic with `rg "fastapi|starlette" backend/app/services/` and confirm `backend/app/services/` contains no HTTP response construction.
- [X] T045 Verify compatibility imports used by existing tests and callers: `from backend.app.media import _parse_range` and the `backend/app/videos.py` `__all__` re-exports; add coverage only if missing, without changing existing assertions.
- [X] T046 Run the final backend and frontend suites from `pyproject.toml` and `frontend/package.json`; confirm all existing backend tests, new service tests, and frontend tests pass.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies; can start immediately.
- **Foundational (Phase 2)**: Depends on Setup; blocks all user stories.
- **User Story 1 (Phase 3)**: Depends on Foundational. This is the MVP.
- **User Story 2 (Phase 4)**: Depends on User Story 1 service modules and route adapters.
- **User Story 3 (Phase 5)**: Depends on User Story 1 and User Story 2.
- **Polish (Phase 6)**: Depends on all desired stories.

### User Story Dependencies

- **US1 (P1)**: No dependency on US2 or US3; delivers the complete contract-preserving extraction.
- **US2 (P2)**: Integrates with US1 but is independently testable by calling services directly and auditing the HTTP boundary.
- **US3 (P3)**: Integrates with US1 and US2 but is independently testable through manifests, OpenAPI diff, and quality gates.

### Within Each User Story

- US1 service tests T007-T014 are written before implementation T016-T023 and must fail at T015.
- Services T016-T023 are implemented before route adapters T025-T032.
- `weights.py` T024 follows `stats_service` T016 and precedes the `stats.py` adapter T027.
- Existing integration tests T033 follow all route adapters.
- US2 boundary tests and audit follow the completed US1 implementation.
- US3 OpenAPI, manifest, and frontend checks follow US2.

### Parallel Opportunities

- Setup: T002 and T003 can run in parallel.
- Foundational: T006 can run in parallel with T004/T005; T004 and T005 both touch `backend/app/main.py` and must be sequential.
- US1 tests: T007-T014 can be written in parallel.
- US1 services: T016-T021 and T023 can be implemented in parallel; T022 depends on T021's `catalog_service` interface; T024 depends on T016.
- US1 adapters: T025-T032 can be implemented in parallel once their services exist.
- US2: T034 can run in parallel with T035; T036 follows T035.
- US3: T038-T040 can run in parallel; T041 and T042 follow.
- Polish: T043 and T044 can run in parallel; T045 and T046 follow.

---

## Parallel Example: User Story 1

```bash
# Write all service tests together:
Task: "Add catalog service tests in tests/unit/services/test_catalog_service.py"
Task: "Add watch service tests in tests/unit/services/test_watch_service.py"
Task: "Add stats service tests in tests/unit/services/test_stats_service.py"
Task: "Add flags service tests in tests/unit/services/test_flags_service.py"
Task: "Add config service tests in tests/unit/services/test_config_service.py"
Task: "Add batch service tests in tests/unit/services/test_batch_service.py"
Task: "Add move service tests in tests/unit/services/test_move_service.py"
Task: "Add media service tests in tests/unit/services/test_media_service.py"

# Implement independent services together:
Task: "Implement backend/app/services/stats_service.py"
Task: "Implement backend/app/services/media_service.py"
Task: "Implement backend/app/services/watch_service.py"
Task: "Implement backend/app/services/flags_service.py"
Task: "Implement backend/app/services/config_service.py"
Task: "Implement backend/app/services/catalog_service.py"
Task: "Implement backend/app/services/move_service.py"

# Convert route modules together after their services exist:
Task: "Refactor backend/app/videos.py"
Task: "Refactor backend/app/watch.py"
Task: "Refactor backend/app/stats.py"
Task: "Refactor backend/app/flags.py"
Task: "Refactor backend/app/config_api.py"
Task: "Refactor backend/app/batch.py"
Task: "Refactor backend/app/move.py"
Task: "Refactor backend/app/media.py"
```

## Parallel Example: User Story 2

```bash
# Boundary test and route audit can start together:
Task: "Add tests/unit/services/test_service_boundaries.py"
Task: "Audit route modules and move remaining logic into services"
```

## Parallel Example: User Story 3

```bash
# Contract and manifest checks can run together:
Task: "Capture and diff the OpenAPI schema"
Task: "Verify dependency and schema drift"
Task: "Verify the frontend contract"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup.
2. Complete Phase 2: Foundational.
3. Complete Phase 3: User Story 1.
4. **STOP and VALIDATE**: Run `uv run pytest tests/ -q` and compare OpenAPI before/after.
5. Deliver the contract-preserving service extraction.

### Incremental Delivery

1. Setup + Foundational: service package, domain errors, scan refactor, error mapping, test fixture.
2. US1: service modules, thin adapters, existing tests green.
3. US2: boundary tests, route audit, shared-rule verification.
4. US3: OpenAPI diff, manifest checks, frontend checks, manual smoke.
5. Polish: cleanup and final full suite.

### Parallel Team Strategy

1. Team completes Setup + Foundational together.
2. After Foundational:
   - Developer A: catalog and batch services/adapters.
   - Developer B: watch, flags, and config services/adapters.
   - Developer C: stats, media, and move services/adapters.
3. After US1: one developer runs US2 audit while another prepares US3 checks.

---

## Notes

- `[P]` tasks touch different files and can run in parallel once their listed dependencies are complete.
- `[US1]`, `[US2]`, and `[US3]` labels map every story task to `spec.md` for traceability.
- Existing integration tests are the behavioral contract and MUST NOT be edited to accommodate the refactor.
- No new models, runtime dependencies, database migrations, or frontend source changes are allowed.
- Commit after each logical group using the repository's conventional commit style.
- Stop at any checkpoint to validate the story independently.

---

## Phase 7: Convergence

- [X] T047 [US2] Add a route-delegation guard test in `tests/unit/services/test_route_delegation.py` that inspects every router module (`videos`, `watch`, `stats`, `flags`, `config_api`, `batch`, `move`, `media`) and fails if it contains SQL, selection/randomness, batch mutation, move remapping, or statistics logic, or if it imports `SESSIONS_CTE`; also monkeypatch the owning service function and assert the endpoint delegates to it, per US2/AC2 (missing).
- [X] T048 [US3] Run the `quickstart.md` Definition-of-Done checks end to end: existing backend and frontend tests, `ruff check .`, frontend production build, OpenAPI before/after diff, schema and dependency diff, route-module audit, and service tests; record evidence and tick each box only after it passes, per US3/AC1-3 (partial).

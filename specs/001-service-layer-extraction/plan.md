# Implementation Plan: Service Layer Extraction

**Branch**: `001-service-layer-extraction` | **Date**: 2026-10-31 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/001-service-layer-extraction/spec.md`

**Note**: This template is filled in by the `/speckit.plan` command; its definition describes the execution workflow.

## Summary

Refactor the existing FastAPI route modules into thin HTTP adapters over a dedicated
`backend/app/services/` layer. Business logic for catalog listing, randomized
selection, watch recording, statistics, flags, runtime configuration, daily batches,
moves, and media range handling moves behind UI-agnostic service functions. Existing
endpoint URLs, request/response payloads, status codes, error details, database
schema, and integration tests remain unchanged. No new runtime dependencies and no
frontend changes are required.

## Technical Context

**Language/Version**: Python 3.10+ (repository declares `>=3.10`; local toolchain is
Python 3.12/3.14 via `uv`)

**Primary Dependencies**: FastAPI, uvicorn, aiosqlite, Pydantic, pydantic-settings;
frontend remains Vue 3, Vite, Chart.js (unchanged)

**Storage**: SQLite via `aiosqlite` with the existing schema (`videos`,
`watch_events`, `user_flags`, `config`, `daily_batches`); local media directory
served from disk

**Testing**: `pytest` for backend; `node --test` for frontend; `ruff` for Python lint

**Target Platform**: Self-hosted local web application on Linux/macOS/Windows;
loopback by default

**Project Type**: Web application (FastAPI backend + Vue frontend)

**Performance Goals**: Preserve current behavior; no new request latency; directory
scans remain incremental; media streaming remains bounded and range-capable

**Constraints**: No endpoint, payload, status-code, schema, or dependency changes;
existing integration tests pass unmodified; no network calls; no user-visible
behavior change

**Scale/Scope**: Single-user local library; up to 500 items per request; batch size
1–500; one active media directory

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
|-----------|------|--------|
| I. Local-First and Private by Default | No new network calls, telemetry, accounts, or services; loopback behavior unchanged | PASS |
| II. Filesystem and Data Containment | Path containment, no delete/overwrite, validated moves, transactional writes preserved | PASS |
| III. Accurate Analytics, Data Durability, and Stable Selection | 30-second session semantics, historical data retention, batch stability, single selection implementation preserved | PASS |
| IV. Explicit API Contracts and Shared Core | Typed Pydantic contracts unchanged; services UI-agnostic; routers become thin adapters | PASS |
| V. Test-First Quality and Simplicity | Existing tests unchanged; new service tests added; no new runtime dependencies; smallest reversible refactor | PASS |

**Gate result**: PASS. No violations; Complexity Tracking is not required.

## Project Structure

### Documentation (this feature)

```text
specs/001-service-layer-extraction/
├── plan.md              # This file (/speckit.plan command output)
├── research.md          # Phase 0 output (/speckit.plan command)
├── data-model.md        # Phase 1 output (/speckit.plan command)
├── quickstart.md        # Phase 1 output (/speckit.plan command)
├── contracts/           # Phase 1 output (/speckit.plan command)
│   ├── http-api.md
│   └── service-layer.md
├── checklists/
│   └── requirements.md
└── tasks.md             # Phase 2 output (/speckit.tasks command - NOT created by /speckit.plan)
```

### Source Code (repository root)

```text
backend/app/
├── main.py                 # App wiring; registers ServiceError -> HTTP mapping
├── config.py               # Settings and path resolution (unchanged)
├── db.py                   # Connection, schema, migrations (unchanged)
├── schemas.py              # Pydantic request/response contracts (unchanged)
├── scan.py                 # Shared media-index infrastructure (UI-agnostic)
├── weights.py              # Single selection implementation (UI-agnostic)
├── services/
│   ├── __init__.py
│   ├── errors.py           # Domain exceptions: NotFound, InvalidInput, Conflict
│   ├── catalog_service.py  # Listing, folder counts, random/weighted selection
│   ├── watch_service.py    # Watch-event validation and persistence
│   ├── stats_service.py    # Session CTE, summary, top, daily, folders
│   ├── flags_service.py    # Favorite/blocked partial updates and listing
│   ├── config_service.py   # Runtime media-directory validation and persistence
│   ├── batch_service.py    # Daily batch create/continue/add/remove/replace
│   ├── move_service.py     # Validated move, ID remap, history/batch preservation
│   └── media_service.py    # Path containment, range parsing, file iteration
├── videos.py               # Thin router over catalog_service
├── watch.py                # Thin router over watch_service
├── stats.py                # Thin router over stats_service
├── flags.py                # Thin router over flags_service
├── config_api.py           # Thin router over config_service
├── batch.py                # Thin router over batch_service
├── move.py                 # Thin router over move_service
└── media.py                # Thin router over media_service (response construction)

tests/
├── conftest.py
├── test_api.py
├── test_batch.py
├── test_config.py
├── test_lifecycle.py
├── test_media.py
├── test_move.py
├── test_scan.py
├── test_watch_stats.py
└── unit/
    └── services/           # New focused service tests
```

**Structure Decision**: Keep the existing single backend application and router
module paths so imports, endpoint registration, and tests remain stable. Add a
`backend/app/services/` package for UI-agnostic domain logic. Keep `db.py`,
`schemas.py`, `config.py`, `scan.py`, and `weights.py` as shared infrastructure.
Route modules retain their public names and `router` objects but delegate to
services.

## Design Decisions

1. **Thin adapters, shared services**: Each route validates/translates HTTP input,
   calls one service function, and returns the service result. Services accept an
   `aiosqlite` connection plus plain arguments and return existing Pydantic models.
2. **Domain errors, centralized mapping**: Services raise `NotFoundError`,
   `InvalidInputError`, or `ConflictError`; `main.py` maps them to 404/400/409 with
   the existing `{"detail": ...}` shape. Pydantic validation remains at the boundary
   and continues to produce 422 responses.
3. **Media transport stays at the edge**: `media_service.py` owns path containment,
   range parsing, and file iteration; `media.py` still constructs `FileResponse`,
   `Response`, and `StreamingResponse`, including 416 headers.
4. **Test seams preserved**: `stats.py` keeps `datetime`/`date` names used by existing
   tests and passes the computed window start into `stats_service`. `media.py`
   re-exports `_parse_range` for the existing test import. `weights.py` remains the
   single selection implementation, imports `SESSIONS_CTE` from `stats_service`, and
   is called by `catalog_service`. `videos.py` keeps its compatibility re-exports
   (`ROOT_FOLDER`, `top_folder`, `fetch_videos`, `fetch_view_weights`,
   `weighted_sample_without_replacement`).
5. **Scan orchestration**: `scan.py` remains shared infrastructure. Its
   `sync_directory` signature is refactored to accept the connection instead of the
   FastAPI app; `main.lifespan` and route adapters update `app.state.video_dir` from
   the returned path.
6. **No contract drift**: `schemas.py`, route paths, response models, status codes,
   and error detail strings are unchanged. No database migration is added.

## Post-Design Constitution Re-Check

| Principle | Post-design evidence | Status |
|-----------|----------------------|--------|
| I. Local-First and Private by Default | Services use only the local SQLite connection and local filesystem; no network imports or calls | PASS |
| II. Filesystem and Data Containment | `move_service` and `media_service` retain containment checks, overwrite refusal, and transactional remapping | PASS |
| III. Accurate Analytics, Data Durability, and Stable Selection | `stats_service` preserves the 30-second session CTE; `batch_service` preserves stored ID order; `weights.py` remains the single selector | PASS |
| IV. Explicit API Contracts and Shared Core | Routers are thin; services are UI-agnostic; Pydantic contracts and public paths are unchanged | PASS |
| V. Test-First Quality and Simplicity | Existing tests remain untouched; service tests are added; no dependencies or schema changes | PASS |

**Post-design result**: PASS. No violations.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations. No complexity exceptions requested.

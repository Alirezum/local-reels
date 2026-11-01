# Research: Service Layer Extraction

**Feature**: `001-service-layer-extraction`
**Date**: 2026-10-31

## Context

The feature request refers to "legacy user and session controllers". This repository
has no modules by those names; its API is implemented by FastAPI router modules for
videos, watch events, statistics, flags, configuration, batches, moves, and media
streaming. The plan therefore applies the same intent to the existing route modules:
extract business logic into a modular, UI-agnostic service layer while preserving
every public contract and the existing integration test suite.

## Decisions

### Decision 1: Extract domain logic into `backend/app/services/`

**Decision**: Create a `backend/app/services/` package with one service module per
domain area, and keep the existing router modules as thin HTTP adapters.

**Rationale**: The routers currently mix transport concerns with SQL, selection,
validation, and orchestration. A service package gives the domain logic a single home
and matches the constitution's shared-core requirement without changing endpoint
registration or module import paths.

**Alternatives considered**:
- **Service classes with dependency injection**: More ceremony and wiring for a
  single-user application; functions taking an `aiosqlite` connection are simpler.
- **Repository pattern**: Adds an abstraction layer the project does not need; the
  existing SQL is small and domain-specific.
- **Move all logic to a new package and rename routers**: Breaks imports and risks
  endpoint registration drift for no user-visible benefit.

### Decision 2: Use domain exceptions with centralized HTTP mapping

**Decision**: Services raise `NotFoundError`, `InvalidInputError`, or `ConflictError`
from `services/errors.py`. `main.py` registers one exception handler that maps them
to 404, 400, and 409 with the existing `{"detail": "..."}` body.

**Rationale**: Services must not import FastAPI or raise `HTTPException` if they are
to remain UI-agnostic. A single handler preserves the current status codes and error
shapes without repeating `try/except` blocks in every route.

**Alternatives considered**:
- **Services raise `HTTPException`**: Simple, but violates the UI-agnostic service
  boundary.
- **Result objects with explicit error codes**: More boilerplate and easy to forget
  to translate in a route.
- **Per-route exception mapping**: Duplicates mapping logic and risks status-code
  drift.

### Decision 3: Keep existing Pydantic schemas as service DTOs

**Decision**: Services accept and return the existing models in `schemas.py`.

**Rationale**: The Pydantic models are already the public contract. Reusing them
avoids a second model layer and mapping code, and guarantees response validation
remains identical.

**Alternatives considered**:
- **Separate domain models plus API mapping**: More layers and more places for field
  names or defaults to drift.
- **Return raw dictionaries**: Weakens typing and increases the chance of accidental
  contract changes.

### Decision 4: Keep `scan.py` and `weights.py` as shared infrastructure

**Decision**: Leave the media-index and weighted-selection implementations in their
current modules. Refactor `scan.sync_directory` to accept the database connection
instead of the FastAPI app, and have `catalog_service` call `weights.py`.

**Rationale**: Both modules are already UI-agnostic (apart from `sync_directory`'s
`app` parameter) and are covered by existing tests. Keeping them avoids unnecessary
file moves and preserves test imports such as `backend.app.scan.video_id_for` and
`backend.app.weights`.

**Alternatives considered**:
- **Move both into `services/`**: Cleaner package shape, but requires compatibility
  shims and adds churn without changing behavior.
- **Leave `sync_directory(app)` unchanged**: Keeps a framework dependency in storage
  logic and conflicts with the service-layer goal.

### Decision 5: Preserve existing test seams

**Decision**: Keep the `datetime` and `date` names in `stats.py` and pass the computed
window start into `stats_service`. Re-export `_parse_range` from `media.py`. Keep
`weights.py` as the single selection module.

**Rationale**: Existing integration tests monkeypatch `backend.app.stats.datetime`,
import `_parse_range` from `backend.app.media`, and monkeypatch
`backend.app.weights.random`. Preserving these seams lets the integration suite run
unchanged, which is the feature's primary acceptance criterion.

**Alternatives considered**:
- **Rewrite the tests to patch service modules**: Prohibited by the spec; existing
  integration tests must not change.
- **Keep all date and range logic in routers**: Would undermine the extraction.

### Decision 6: No dependency, schema, or frontend changes

**Decision**: Do not add runtime dependencies, alter `db.py`'s schema, or change
frontend code.

**Rationale**: The refactor is internal. The constitution requires local-first
behavior, no new deployment model, and public-contract stability.

**Alternatives considered**:
- **Add a dependency-injection or service framework**: Unnecessary for this codebase.
- **Add a database migration for service ownership**: The schema is unchanged; a
  migration would add risk without benefit.

## Open Questions

None. The scope assumption is documented in `spec.md` and `plan.md`; if the intended
codebase is different, planning must be restarted with the correct repository.

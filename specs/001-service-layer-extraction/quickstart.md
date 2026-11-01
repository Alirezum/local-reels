# Quickstart Validation: Service Layer Extraction

**Feature**: `001-service-layer-extraction`
**Date**: 2026-10-31

This guide validates that the refactor preserves the public contract and the existing
behavior. It is a run/validation guide, not an implementation guide.

## Prerequisites

- Python 3.10+ and `uv`
- Node.js 18+ and npm (only needed for the frontend build/test gates)
- `ffprobe` optional; playback and tests work without it
- A writable temporary media directory and database path

## Setup

From the repository root:

```bash
uv sync
cd frontend && npm install && npm run build && cd ..
```

For an isolated manual run:

```bash
export VIDEO_DIR="$(mktemp -d)"
export DB_PATH="$(mktemp -u).db"
uv run python -m backend
```

The server binds to `127.0.0.1:8000` by default.

## Automated Gates

Run these before and after the refactor; results must be identical except for new
service unit tests.

```bash
uv run pytest
uv run ruff check .
cd frontend && npm test && npm run build
```

Expected:
- All pre-existing backend tests pass.
- All pre-existing frontend tests pass.
- `ruff check .` reports no errors.
- The frontend production build succeeds.

## Contract Preservation Checks

### 1. Existing tests unchanged

```bash
git diff -- tests/
```

Expected: no diff. The refactor MUST NOT modify existing integration tests.

### 2. Public OpenAPI shape unchanged

Capture the schema before the refactor:

```bash
uv run python -c "import json; from backend.app.main import app; print(json.dumps(app.openapi(), indent=2, sort_keys=True))" > /tmp/openapi-before.json
```

After the refactor, capture it again and compare:

```bash
uv run python -c "import json; from backend.app.main import app; print(json.dumps(app.openapi(), indent=2, sort_keys=True))" > /tmp/openapi-after.json
diff -u /tmp/openapi-before.json /tmp/openapi-after.json
```

Expected: no differences in paths, operations, request bodies, response schemas, or
status codes. (Documentation text may differ only if intentionally updated.)

### 3. No schema or dependency drift

```bash
git diff -- backend/app/db.py pyproject.toml uv.lock frontend/package.json frontend/package-lock.json
```

Expected: no diff. No migration and no new dependency are part of this feature.

### 4. Route adapters are thin

```bash
rg -n "SELECT|INSERT|UPDATE|DELETE|random\.|shutil\.move" backend/app/*.py
```

Expected: SQL and mutation logic appear only in `backend/app/services/`, `db.py`, or
`scan.py`, not in the route modules. `weights.py` remains the single randomized
selection implementation.

## Manual Smoke Test

With the server running and at least one media file in `VIDEO_DIR`:

```bash
curl -sS http://127.0.0.1:8000/api/health
curl -sS http://127.0.0.1:8000/api/videos
curl -sS http://127.0.0.1:8000/api/videos/folders
curl -sS http://127.0.0.1:8000/api/config
```

Expected:
- `/api/health` returns `{"status":"ok"}`.
- `/api/videos` returns a JSON array of `VideoOut` objects.
- `/api/videos/folders` returns `FolderOut` objects with `(root)` last.
- `/api/config` returns the configured directory, `exists: true`, and the visible
  video count.

Exercise the write paths with a known video ID:

```bash
VIDEO_ID="<id from /api/videos>"
curl -sS -X POST http://127.0.0.1:8000/api/flags \
  -H 'content-type: application/json' \
  -d "{\"video_id\":\"$VIDEO_ID\",\"favorite\":true}"

curl -sS -X POST http://127.0.0.1:8000/api/watch \
  -H 'content-type: application/json' \
  -d "{\"video_id\":\"$VIDEO_ID\",\"start_time\":0,\"end_time\":5,\"duration_watched\":5}"

curl -sS http://127.0.0.1:8000/api/stats/summary
```

Expected:
- Flags response is `{"favorite":true,"blocked":false}`.
- Watch response is `{"ok":true}`.
- Summary shows the recorded watch time and one view.

Exercise batch and move behavior:

```bash
curl -sS -X POST http://127.0.0.1:8000/api/batch/new \
  -H 'content-type: application/json' \
  -d '{"date":"2026-10-31","size":2}'

curl -sS "http://127.0.0.1:8000/api/batch?date=2026-10-31"

curl -sS -X POST http://127.0.0.1:8000/api/videos/move \
  -H 'content-type: application/json' \
  -d "{\"video_id\":\"$VIDEO_ID\",\"folder\":\"Archive\"}"
```

Expected:
- The batch is created with a stable order.
- Re-fetching the batch returns the same order.
- A successful move returns a new `id` and `relpath`; re-fetching the batch still
  contains the moved video at the same position.

## Service-Level Tests

New tests under `tests/unit/services/` should call service functions directly with a
test `aiosqlite` connection. They must not start an HTTP server and must cover:

- Catalog filtering, folder counts, and weighted/random selection delegation.
- Watch validation and persistence.
- Stats session grouping, zero-fill, and ordering.
- Flags partial updates and blocked listing.
- Config validation and persistence.
- Batch create/continue/add/remove/replace and stable order.
- Move containment, conflict handling, and history/batch remapping.
- Media path containment and range parsing.

Run them with:

```bash
uv run pytest tests/unit/services -q
```

## Definition of Done

- [ ] Existing backend and frontend tests pass unchanged.
- [ ] `ruff check .` passes.
- [ ] Frontend production build succeeds.
- [ ] OpenAPI contract diff is empty.
- [ ] No schema or dependency diff.
- [ ] Route modules contain no SQL, selection, batch mutation, move remapping, or
      statistics logic.
- [ ] New service tests pass.

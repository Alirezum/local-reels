# Service Layer Contract: Service Layer Extraction

**Feature**: `001-service-layer-extraction`
**Status**: Internal contract for this refactor

## Rules

- Service modules MUST NOT import `fastapi`, `starlette`, or any request/response
  type.
- Services accept an `aiosqlite.Connection` and plain values, and return existing
  Pydantic models or plain dictionaries.
- Services MUST NOT change the database schema or write new tables.
- Services raise domain errors; HTTP status mapping belongs to `main.py` or the
  media route adapter.

## Domain Errors

`backend/app/services/errors.py`:

```python
class ServiceError(Exception): ...
class NotFoundError(ServiceError): ...
class InvalidInputError(ServiceError): ...
class ConflictError(ServiceError): ...
```

`main.py` maps:

| Error | HTTP status | Body |
|-------|-------------|------|
| `NotFoundError` | 404 | `{"detail": str(error)}` |
| `InvalidInputError` | 400 | `{"detail": str(error)}` |
| `ConflictError` | 409 | `{"detail": str(error)}` |

Pydantic validation remains at the route boundary and continues to produce 422.

## Catalog Service

`backend/app/services/catalog_service.py`

```python
async def fetch_videos(
    conn: aiosqlite.Connection,
    *,
    folder: str | list[str] | None = None,
    favorites_only: bool = False,
    include_blocked: bool = False,
) -> list[VideoOut]: ...

async def list_videos(
    conn: aiosqlite.Connection,
    *,
    folders: list[str] | None,
    favorites_only: bool,
) -> list[VideoOut]: ...

async def random_videos(
    conn: aiosqlite.Connection,
    *,
    limit: int | None,
    order: str,
    folders: list[str] | None,
    favorites_only: bool,
) -> list[VideoOut]: ...

async def list_folders(
    conn: aiosqlite.Connection,
    video_dir: Path,
) -> list[FolderOut]: ...

def top_folder(relpath: str) -> str: ...
```

**Behavioral invariants**:
- `fetch_videos` returns visible, non-blocked rows by default, ordered by `relpath`.
- Folder filters preserve the current `LIKE '<folder>/%'` and `(root)` semantics.
- `random_videos` delegates weighted selection to `weights.py`; no interface layer
  reimplements randomness.
- `list_folders` includes empty directories from disk and orders `(root)` last.

## Watch Service

`backend/app/services/watch_service.py`

```python
async def record_watch(
    conn: aiosqlite.Connection,
    payload: WatchIn,
) -> dict[str, bool]: ...
```

**Behavioral invariants**:
- Unknown `video_id` raises `NotFoundError("Unknown video_id")`.
- Duration is clamped to `0..3600`.
- Inserts one `watch_events` row and commits.

## Stats Service

`backend/app/services/stats_service.py`

```python
VIEW_GAP_SECONDS = 30
SESSIONS_CTE: str
FOLDER_EXPR: str

async def summary(conn: aiosqlite.Connection) -> SummaryOut: ...
async def top_videos(conn: aiosqlite.Connection, limit: int) -> list[TopVideoOut]: ...
async def daily(conn: aiosqlite.Connection, days: int, start: date) -> list[DailyOut]: ...
async def folders(conn: aiosqlite.Connection, days: int, start: date) -> list[FolderStatOut]: ...
```

**Behavioral invariants**:
- The 30-second session CTE is unchanged.
- `daily` and `folders` receive the UTC window start from the route adapter so the
  existing `stats.datetime` test seam remains effective.
- Rounding, zero-filling, and ordering are unchanged.

## Flags Service

`backend/app/services/flags_service.py`

```python
async def set_flags(conn: aiosqlite.Connection, payload: FlagIn) -> dict[str, bool]: ...
async def list_blocked(conn: aiosqlite.Connection) -> list[dict[str, str]]: ...
```

**Behavioral invariants**:
- Both flag fields absent raises `InvalidInputError("Nothing to update")`.
- Unknown video raises `NotFoundError("Unknown video_id")`.
- Partial updates preserve unset fields; response reflects the persisted row.

## Config Service

`backend/app/services/config_service.py`

```python
async def get_config(
    conn: aiosqlite.Connection,
    video_dir: Path,
) -> ConfigOut: ...

async def update_config(
    conn: aiosqlite.Connection,
    payload: ConfigIn,
    *,
    base: Path,
) -> tuple[Path, ConfigOut]: ...
```

**Behavioral invariants**:
- `update_config` resolves the candidate, requires an existing directory, persists
  `video_dir`, and syncs the media index.
- Invalid candidates raise `InvalidInputError(f"Not a valid directory: {candidate}")`
  and leave the previous setting and library intact.
- The route adapter sets `app.state.video_dir` from the returned path.

## Batch Service

`backend/app/services/batch_service.py`

```python
async def get_batch(conn, date: str) -> BatchOut: ...
async def get_previous(conn, before: str) -> BatchOut: ...
async def new_batch(conn, payload: BatchNewIn) -> BatchOut: ...
async def continue_batch(conn, payload: BatchContinueIn) -> BatchOut: ...
async def add_random(conn, payload: BatchAddIn) -> BatchOut: ...
async def remove_from_batch(conn, date: str, video_id: str) -> BatchOut: ...
async def replace_in_batch(conn, payload: BatchReplaceIn) -> BatchOut: ...
```

**Behavioral invariants**:
- Missing batch/source raises `NotFoundError` with the existing detail strings.
- Empty scope raises `InvalidInputError("No videos available for this scope")`.
- Exhausted add raises `InvalidInputError("No more videos to add")`.
- Stored ID order is never reshuffled during render.
- New picks are clamped to the available library size.
- Blocked videos remain excluded from the candidate pool.

## Move Service

`backend/app/services/move_service.py`

```python
async def move_video(
    conn: aiosqlite.Connection,
    payload: MoveIn,
    *,
    media_root: Path,
) -> dict[str, str]: ...
```

**Behavioral invariants**:
- Unknown video raises `NotFoundError("Unknown video_id")`.
- Invalid folder names raise `InvalidInputError("Invalid folder name")`.
- Traversal or non-contained targets raise `InvalidInputError("Invalid folder")`.
- Missing target parent raises `InvalidInputError(f"Folder does not exist: {folder}")`.
- Existing target raises `ConflictError(f"Target already exists: {folder}/{filename}")`.
- Duplicate path record raises `ConflictError("A record for this path already exists")`.
- On success: move the file, update `videos`, `watch_events`, `user_flags`, and
  `daily_batches` in one transaction, then commit.

## Media Service

`backend/app/services/media_service.py`

```python
def resolve_media_path(root: Path, rel: str) -> Path: ...
def parse_range(header: str, size: int) -> tuple[int, int] | None: ...
def file_iter(path: Path, start: int, length: int) -> Iterator[bytes]: ...
```

**Behavioral invariants**:
- Resolved paths MUST be inside `root` and be regular files.
- `parse_range` preserves the existing accepted/rejected header behavior.
- `file_iter` reads bounded chunks (1 MiB).
- `media.py` re-exports `_parse_range` for the existing test import and constructs
  the HTTP responses, including 416 headers.

## Route Adapter Contract

Each route module MUST:

1. Read `conn` and `video_dir` from `request.app.state`.
2. Call `scan.sync_directory(conn)` only where the current handler does.
3. Delegate domain work to one service function.
4. Update `request.app.state.video_dir` when a service returns a new path.
5. Return the service result or let domain errors reach the centralized handler.

Route modules MUST NOT contain SQL, selection, batch mutation, move remapping, or
statistics logic after the refactor.

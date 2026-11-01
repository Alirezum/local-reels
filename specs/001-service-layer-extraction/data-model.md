# Data Model: Service Layer Extraction

**Feature**: `001-service-layer-extraction`
**Date**: 2026-10-31

## Overview

This refactor does not change the persisted data model. The entities below describe
the existing SQLite schema and the in-memory service objects that move between the
HTTP adapters and the new service layer. Field names, types, constraints, and
relationships are unchanged.

## Persisted Entities

### Video

Represents a media file indexed from the configured media directory.

| Field | Type | Constraints / Notes |
|-------|------|---------------------|
| `id` | TEXT | Primary key; `sha1(relpath)[:16]`, stable for a given relative path |
| `filename` | TEXT | Unique; POSIX path relative to the media root, e.g. `trips/paris.mp4` |
| `path` | TEXT | Absolute filesystem path of the indexed file |
| `type` | TEXT | `"video"` or `"image"`; defaults to `"video"` |
| `duration` | REAL | Seconds; `0` for images or when probing is unavailable |
| `size` | INTEGER | File size in bytes |
| `mtime` | REAL | Filesystem modification time used for incremental probing |
| `removed` | INTEGER | `0` visible, `1` missing from disk but retained for history |
| `created_at` | TEXT | UTC timestamp in `YYYY-MM-DDTHH:MM:SSZ` form |

**Invariants**:
- `filename` is unique and is the stable identity input for `id`.
- A missing file is marked `removed = 1`; its row and history are retained.
- Restoring a file at the same relative path reuses the same `id` and `created_at`.
- Moving a file changes its relative path and therefore its `id`; the move service
  remaps dependent records atomically.

### WatchEvent

Represents one watch-time flush from the frontend.

| Field | Type | Constraints / Notes |
|-------|------|---------------------|
| `id` | INTEGER | Primary key, autoincrement |
| `video_id` | TEXT | Foreign key to `videos.id` |
| `start_time` | REAL | Playback start offset in seconds |
| `end_time` | REAL | Playback end offset in seconds |
| `duration_watched` | REAL | Seconds actually watched; API constrains `0..3600` |
| `created_at` | TEXT | UTC timestamp used for session grouping |

**Invariants**:
- Events are appended, never updated by the API.
- A watch event may only reference an existing video.
- Session semantics are derived, not stored: consecutive events for the same video
  less than 30 seconds apart form one view.

### UserFlag

Represents the user's favorite/blocked state for a video.

| Field | Type | Constraints / Notes |
|-------|------|---------------------|
| `video_id` | TEXT | Primary key; foreign key to `videos.id` |
| `favorite` | INTEGER | `0` or `1` |
| `blocked` | INTEGER | `0` or `1` |
| `updated_at` | TEXT | UTC timestamp of the last change |

**Invariants**:
- Flags are keyed by the stable video ID.
- Partial updates only change supplied fields; absent fields retain their values.
- Blocked videos are excluded from the feed and folder counts but retained in the
  database for later unblocking.

### Config

Key/value runtime settings.

| Field | Type | Constraints / Notes |
|-------|------|---------------------|
| `key` | TEXT | Primary key |
| `value` | TEXT | Setting value |

**Known keys**:
- `video_dir`: absolute path to the active media directory. When present, it takes
  precedence over the environment-backed `VIDEO_DIR`.

### DailyBatch

A stable, per-day ordered selection of videos.

| Field | Type | Constraints / Notes |
|-------|------|---------------------|
| `date` | TEXT | Primary key; `YYYY-MM-DD` |
| `size` | INTEGER | Requested size, `1..500` |
| `folder` | TEXT | Optional top-level folder scope; `NULL` means all folders |
| `video_ids` | TEXT | JSON array of video IDs in display order |
| `created_at` | TEXT | UTC timestamp |

**Invariants**:
- The stored order is authoritative; rendering must not reshuffle.
- IDs that no longer resolve (deleted/blocked/out of scope) are filtered at render
  time but remain in the stored list.
- A move remaps IDs in every stored batch without changing their positions.
- Removing, adding, or replacing an item rewrites only the stored ID list.

## Derived Read Models

These are computed from the persisted entities and returned by the API; they are not
new tables.

| Model | Fields | Source |
|-------|--------|--------|
| `VideoOut` | `id`, `filename`, `relpath`, `type`, `url`, `duration`, `size`, `favorite`, `created_at` | `videos` + `user_flags` |
| `FolderOut` | `name`, `count` | grouped `videos.filename`; empty directories included from disk |
| `SummaryOut` | `total_watch_seconds`, `total_views`, `videos_watched` | `watch_events` sessions |
| `TopVideoOut` | `video_id`, `filename`, `watch_seconds`, `views` | `watch_events` + `videos` |
| `DailyOut` | `date`, `watch_seconds`, `views` | `watch_events` sessions, zero-filled |
| `FolderStatOut` | `folder`, `watch_seconds`, `views` | sessions + top-level path segment |
| `BatchOut` | `date`, `size`, `folder`, `videos` | `daily_batches` + resolved `VideoOut` |

## Service-Layer Objects

### Domain Errors

`backend/app/services/errors.py` defines:

- `ServiceError`: base class.
- `NotFoundError`: maps to HTTP 404.
- `InvalidInputError`: maps to HTTP 400.
- `ConflictError`: maps to HTTP 409.

No service imports FastAPI. The HTTP mapping lives in `main.py` and preserves the
existing `{"detail": "..."}` response shape.

### Service Boundaries

| Service | Responsibilities | Depends on |
|---------|------------------|------------|
| `catalog_service` | Fetch/filter/sort media, folder counts, random and weighted selection | `videos`, `user_flags`, `weights` |
| `watch_service` | Validate video existence, clamp duration, append watch event | `videos`, `watch_events` |
| `stats_service` | Session CTE, summary, top videos, daily and folder aggregates | `watch_events`, `videos` |
| `flags_service` | Partial favorite/blocked updates, blocked listing | `user_flags`, `videos` |
| `config_service` | Validate and persist `video_dir`, return config summary | `config`, `videos`, `scan` |
| `batch_service` | Create, continue, add, remove, replace, render batches | `daily_batches`, `videos`, `user_flags` |
| `move_service` | Validate move target, move file, remap IDs and history | `videos`, `watch_events`, `user_flags`, `daily_batches`, filesystem |
| `media_service` | Resolve contained paths, parse ranges, iterate file chunks | filesystem |

## State Transitions

### Video visibility

```text
indexed (removed=0) --file missing--> removed (removed=1)
removed (removed=1) --file restored--> indexed (removed=0), same id/created_at
```

### Video move

```text
video at old relpath
  -> validate folder and target (no traversal, no overwrite, no duplicate record)
  -> move file on disk
  -> update videos.id/filename/path in one transaction
  -> update watch_events.video_id, user_flags.video_id, daily_batches.video_ids
  -> commit
```

Failure before commit must leave the file and database in their prior state, or in a
recoverable state with the file and its history still intact.

### Batch lifecycle

```text
absent --new--> stored ordered IDs
stored --continue--> new date, same ordered IDs
stored --add-random--> ordered IDs + one candidate
stored --remove--> ordered IDs minus one
stored --replace--> same position, new ID
stored --render--> resolved VideoOut list in stored order
```

## Validation Rules

- Watch duration: `0 <= duration_watched <= 3600` (Pydantic `Field`).
- Batch date: `YYYY-MM-DD` (Pydantic pattern); malformed path dates return 400.
- Batch size: `1..500`; the service clamps the actual pick count to the library size.
- Batch folder: optional top-level name; empty/whitespace normalizes to `None`.
- Move folder: no `..`, no `/`, no `\`, no leading `.`; target parent must exist and
  be inside the media root; existing target is a conflict.
- Config directory: must resolve to an existing directory; invalid values return 400
  and leave the previous setting and library intact.
- Media path: resolved path must be inside the media root and be a regular file.
- Range: malformed header returns 416 `{"detail": "Invalid range"}`; unsatisfiable
  range returns 416 with `Content-Range: bytes */<size>` and an empty body.

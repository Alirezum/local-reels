# HTTP API Contract: Service Layer Extraction

**Feature**: `001-service-layer-extraction`
**Status**: Frozen for this refactor

## Contract Rules

- Every path, method, request field, response field, status code, and error detail
  string below MUST remain unchanged.
- JSON error responses use `{"detail": "<message>"}`. Pydantic validation failures
  continue to return HTTP 422 with FastAPI's standard validation error body.
- No authentication or authorization headers are required; the service is local.
- Response models are the existing Pydantic models in `backend/app/schemas.py`.

## Shared Models

### VideoOut

```json
{
  "id": "16 lowercase hex characters",
  "filename": "display name (basename)",
  "relpath": "POSIX path relative to the media root",
  "type": "video | image",
  "url": "/videos/<URL-encoded relpath>",
  "duration": 0.0,
  "size": 0,
  "favorite": false,
  "created_at": "YYYY-MM-DDTHH:MM:SSZ"
}
```

### FolderOut

```json
{"name": "Alpha", "count": 2}
```

`name` may be `"(root)"` for files at the media root.

### SummaryOut

```json
{"total_watch_seconds": 0.0, "total_views": 0, "videos_watched": 0}
```

### TopVideoOut

```json
{"video_id": "...", "filename": "relpath", "watch_seconds": 0.0, "views": 0}
```

### DailyOut

```json
{"date": "YYYY-MM-DD", "watch_seconds": 0.0, "views": 0}
```

### FolderStatOut

```json
{"folder": "Alpha | (root)", "watch_seconds": 0.0, "views": 0}
```

### ConfigOut

```json
{"video_dir": "/absolute/path", "exists": true, "video_count": 0}
```

### BatchOut

```json
{
  "date": "YYYY-MM-DD",
  "size": 10,
  "folder": "Alpha | null",
  "videos": [VideoOut]
}
```

## Endpoints

### GET `/api/health`

- **Response**: `200 {"status": "ok"}`
- **Notes**: No database access.

### GET `/api/videos`

- **Query**:
  - `folder`: repeatable string; top-level or nested folder prefix; `"(root)"`
    selects root-level files.
  - `favorites`: boolean, default `false`.
- **Response**: `200 [VideoOut]`, sorted by `relpath`.
- **Notes**: Blocked videos are excluded. The handler syncs the media index before
  listing.

### GET `/api/videos/random`

- **Query**:
  - `limit`: optional integer `1..500`.
  - `order`: `"weighted"` (default) or `"random"`.
  - `folder`: repeatable string.
  - `favorites`: boolean, default `false`.
- **Response**: `200 [VideoOut]`.
- **Errors**: `422` for invalid query values.

### GET `/api/videos/folders`

- **Response**: `200 [FolderOut]`.
- **Ordering**: `(root)` last; other names case-insensitively ascending.
- **Notes**: Includes existing empty directories from disk; excludes hidden and
  non-directory entries.

### POST `/api/videos/move`

- **Request**:

```json
{"video_id": "...", "folder": "Alpha"}
```

- **Response**: `200 {"id": "<new id>", "relpath": "<new relpath>"}`
- **Errors**:
  - `400 Invalid folder`, `Invalid folder name`, `Folder does not exist: <folder>`
  - `404 Unknown video_id`
  - `409 Target already exists: <folder>/<filename>`,
    `A record for this path already exists`
  - `422` for invalid request body
- **Side effects**: Moves the file, updates the video ID/path, remaps watch events,
  user flags, and stored batch IDs in one transaction.

### POST `/api/flags`

- **Request**:

```json
{"video_id": "...", "favorite": true, "blocked": false}
```

  Both flag fields are optional, but at least one MUST be supplied.
- **Response**: `200 {"favorite": true, "blocked": false}`
- **Errors**:
  - `400 Nothing to update`
  - `404 Unknown video_id`
  - `422` for invalid request body
- **Notes**: Partial updates preserve unset fields.

### GET `/api/blocked`

- **Response**: `200 [{"id": "...", "relpath": "..."}]`, ordered by `relpath`.
- **Notes**: Only visible blocked videos are returned.

### POST `/api/watch`

- **Request**:

```json
{
  "video_id": "...",
  "start_time": 0,
  "end_time": 5,
  "duration_watched": 5
}
```

- **Constraints**: `0 <= duration_watched <= 3600`.
- **Response**: `200 {"ok": true}`
- **Errors**:
  - `404 Unknown video_id`
  - `422` for invalid or missing fields
- **Notes**: Duration is clamped to `0..3600` in the service. The event is appended.

### GET `/api/stats/summary`

- **Response**: `200 SummaryOut`
- **Notes**: Views are derived from 30-second watch sessions.

### GET `/api/stats/top-videos`

- **Query**: `limit` integer `1..100`, default `10`.
- **Response**: `200 [TopVideoOut]`, ordered by `watch_seconds` descending.
- **Errors**: `422` for invalid `limit`.

### GET `/api/stats/daily`

- **Query**: `days` integer `1..365`, default `30`.
- **Response**: `200 [DailyOut]`, zero-filled for every day in the window.
- **Errors**: `422` for invalid `days`.

### GET `/api/stats/folders`

- **Query**: `days` integer `1..365`, default `30`.
- **Response**: `200 [FolderStatOut]`, ordered by `watch_seconds` descending.
- **Errors**: `422` for invalid `days`.

### GET `/api/config`

- **Response**: `200 ConfigOut`
- **Notes**: `video_count` counts visible, non-blocked videos.

### POST `/api/config`

- **Request**:

```json
{"video_dir": "/absolute/or/relative/path"}
```

- **Response**: `200 ConfigOut`
- **Errors**:
  - `400 Not a valid directory: <candidate>`
  - `422` for invalid request body
- **Side effects**: Persists the path in `config`, syncs the new directory, and
  leaves the previous configuration and library intact on failure.

### GET `/videos/{rel:path}`

- **Response**:
  - `200` full file, headers include `Accept-Ranges: bytes` and `Content-Length`.
  - `206` partial content, headers include `Content-Range`, `Content-Length`,
    `Accept-Ranges`.
- **Errors**:
  - `400 Invalid filename`
  - `404 Video not found`
  - `416` malformed range: `{"detail": "Invalid range"}`
  - `416` unsatisfiable range: empty body, `Content-Range: bytes */<size>`,
    `Accept-Ranges: bytes`
- **Notes**: Paths are resolved and confined to the media root; symlinks escaping the
  root are rejected.

### GET `/api/batch`

- **Query**: `date` in `YYYY-MM-DD`.
- **Response**: `200 BatchOut`
- **Errors**: `404 No batch for this date`, `422` for malformed date.

### GET `/api/batch/previous`

- **Query**: `before` in `YYYY-MM-DD`.
- **Response**: `200 BatchOut` for the most recent batch before `before`.
- **Errors**: `404 No previous batch`, `422` for malformed date.

### POST `/api/batch/new`

- **Request**:

```json
{"date": "YYYY-MM-DD", "size": 10, "folder": "Alpha"}
```

  `folder` is optional.
- **Response**: `200 BatchOut`
- **Errors**:
  - `400 No videos available for this scope`
  - `422` for invalid date/size/body
- **Notes**: Actual picks are clamped to the available library size.

### POST `/api/batch/continue`

- **Request**:

```json
{"date": "YYYY-MM-DD", "from_date": "YYYY-MM-DD"}
```

- **Response**: `200 BatchOut` with the source batch's ordered IDs.
- **Errors**: `404 No previous batch`, `422` for malformed dates.

### POST `/api/batch/add-random`

- **Request**:

```json
{"date": "YYYY-MM-DD"}
```

- **Response**: `200 BatchOut` with one new candidate appended.
- **Errors**:
  - `400 No more videos to add`
  - `404 No batch for this date`
  - `422` for malformed date

### DELETE `/api/batch/{date}/{video_id}`

- **Response**: `200 BatchOut` without the removed ID.
- **Errors**:
  - `400 Invalid date, expected YYYY-MM-DD`
  - `404 No batch for this date`
  - `404 Video is not in this batch`

### POST `/api/batch/replace`

- **Request**:

```json
{"date": "YYYY-MM-DD", "old_id": "...", "new_id": "..."}
```

- **Response**: `200 BatchOut` with the new ID in the old ID's position.
- **Errors**:
  - `404 No batch for this date`
  - `404 Video is not in this batch`
  - `404 Unknown video_id`
  - `422` for malformed date or body

## Non-API Routes

When `frontend/dist` exists, the app serves the built SPA at `/`, static assets at
`/assets`, and falls back to `index.html` for non-API paths. These routes are not
changed by this refactor.

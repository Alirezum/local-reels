# Data Model: Native Offline Reels App

**Feature**: `003-native-reels-mvp` | **Date**: 2026-12-03

All data lives in a private SQLite database in the app sandbox. The desktop SQLite
schema, FastAPI models, and HTTP contracts are unchanged. Times are epoch milliseconds
unless stated otherwise.

## Entities

### MediaSource

The user's active library selection. Only one source is active at a time.

| Field | Type | Rules |
|-------|------|-------|
| `kind` | `library` \| `album` | Required; `library` means the whole system media library |
| `platform_id` | text | Album identifier, or `all` for the whole library |
| `display_name` | text | Shown in settings and onboarding |
| `permission_scope` | `full` \| `limited` \| `denied` | Last observed platform state |
| `last_indexed_at` | integer | Last completed scan |

Stored as keys in `settings`: `source.kind`, `source.platform_id`,
`source.display_name`, `source.permission_scope`, `source.last_indexed_at`.

### MediaItem

One photo or video known to the app. Rows are never hard-deleted in the MVP so that
flags and history survive a missing file.

| Field | Type | Rules |
|-------|------|-------|
| `asset_id` | text, PK | Platform asset identity; non-empty |
| `source_id` | text | Album ID or `all`; last source that indexed this item |
| `display_name` | text | File name snapshot; non-empty |
| `album_path` | text | Album display path snapshot; may be empty |
| `media_type` | text | `video` or `image` |
| `duration_ms` | integer | Videos only; 0 for images |
| `width`, `height` | integer | Pixel dimensions; 0 when unknown |
| `modified_at` | integer | Platform modification time; used to retry broken items |
| `favorite` | integer | 0 or 1 |
| `hidden` | integer | 0 or 1 |
| `broken` | integer | 0 or 1; set after a decode/load failure |
| `available` | integer | 0 or 1; 0 after a full scan no longer sees the asset |
| `first_seen_at` | integer | First index time |
| `last_seen_at` | integer | Most recent successful index time |
| `last_error` | text, nullable | Short diagnostic for the last failure; no paths or personal data beyond the display name |

**Uniqueness**: `asset_id` alone identifies an item. Duplicate display names in
different albums remain distinct.

**Eligibility**: `source_id = active_source_id AND available = 1 AND hidden = 0 AND
broken = 0`.

### WatchEvent

One flushed interval of actual playback. Raw events are the source of truth; views are
derived, never stored as a counter.

| Field | Type | Rules |
|-------|------|-------|
| `id` | integer, PK, autoincrement | |
| `asset_id` | text | Required; no foreign key so history survives a future media cleanup |
| `started_at` | integer | Playback start; `<= ended_at` |
| `ended_at` | integer | Playback end |
| `watched_ms` | integer | `0 <= watched_ms <= 3_600_000`; paused/backgrounded time excluded |
| `recorded_at` | integer | Flush time; used for the 30-second view gap |

**Indexes**: `(asset_id, recorded_at)` and `(recorded_at)`.

### ViewSession (derived)

A grouping of watch events for one asset. A new session starts when the gap between
consecutive `recorded_at` values is at least **30,000 ms**. Continuous watching is one
session. The dashboard will read this later; the MVP does not display it.

### Preference

Small settings stored in `settings`:

| Key | Values | Default |
|-----|--------|---------|
| `source.kind` | `library` \| `album` | unset (onboarding required) |
| `source.platform_id` | text | `all` |
| `source.display_name` | text | `All media` |
| `source.permission_scope` | `full` \| `limited` \| `denied` | `denied` |
| `source.last_indexed_at` | integer | 0 |
| `feed.order` | `weighted` \| `random` | `weighted` |
| `player.muted` | `0` \| `1` | `1` |

### FeedRound (in memory)

Not persisted. A round is a list of eligible asset IDs ordered by the active strategy.
The controller tracks the active index, the last-shown asset ID, and whether the feed is
at the end of the round. A new round is built at startup, when the source or order
changes, when the library is rescanned, or when the user swipes past the last item.

## SQLite Schema (version 1)

```sql
PRAGMA journal_mode = WAL;

CREATE TABLE media_items (
    asset_id      TEXT PRIMARY KEY,
    source_id     TEXT NOT NULL,
    display_name  TEXT NOT NULL,
    album_path    TEXT NOT NULL DEFAULT '',
    media_type    TEXT NOT NULL CHECK (media_type IN ('video', 'image')),
    duration_ms   INTEGER NOT NULL DEFAULT 0,
    width         INTEGER NOT NULL DEFAULT 0,
    height        INTEGER NOT NULL DEFAULT 0,
    modified_at   INTEGER NOT NULL DEFAULT 0,
    favorite      INTEGER NOT NULL DEFAULT 0 CHECK (favorite IN (0, 1)),
    hidden        INTEGER NOT NULL DEFAULT 0 CHECK (hidden IN (0, 1)),
    broken        INTEGER NOT NULL DEFAULT 0 CHECK (broken IN (0, 1)),
    available     INTEGER NOT NULL DEFAULT 1 CHECK (available IN (0, 1)),
    first_seen_at INTEGER NOT NULL,
    last_seen_at  INTEGER NOT NULL,
    last_error    TEXT
);

CREATE INDEX idx_media_source ON media_items (source_id, available, hidden, broken);

CREATE TABLE watch_events (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    asset_id    TEXT NOT NULL,
    started_at  INTEGER NOT NULL,
    ended_at    INTEGER NOT NULL,
    watched_ms  INTEGER NOT NULL CHECK (watched_ms BETWEEN 0 AND 3600000),
    recorded_at INTEGER NOT NULL
);

CREATE INDEX idx_watch_asset ON watch_events (asset_id, recorded_at);
CREATE INDEX idx_watch_time  ON watch_events (recorded_at);

CREATE TABLE settings (
    key        TEXT PRIMARY KEY,
    value      TEXT NOT NULL,
    updated_at INTEGER NOT NULL
);
```

## Derived Queries

### Discovery weights

Views and watched time are derived from the event log with a 30-second session gap:

```sql
WITH ordered AS (
    SELECT asset_id, recorded_at, watched_ms,
           LAG(recorded_at) OVER (
               PARTITION BY asset_id ORDER BY recorded_at, id
           ) AS previous_at
    FROM watch_events
), sessions AS (
    SELECT asset_id, watched_ms,
           CASE
               WHEN previous_at IS NULL
                    OR recorded_at - previous_at >= 30000
               THEN 1 ELSE 0
           END AS is_new_view
    FROM ordered
)
SELECT asset_id,
       SUM(watched_ms)  AS watched_ms,
       SUM(is_new_view) AS views
FROM sessions
GROUP BY asset_id;
```

The weight formula, ordering, and round rules are normative in
[contracts/discovery-selection.md](./contracts/discovery-selection.md).

### Eligible items

```sql
SELECT asset_id, display_name, album_path, media_type, duration_ms, favorite, hidden
FROM media_items
WHERE source_id = ? AND available = 1 AND hidden = 0 AND broken = 0;
```

### Hidden items

```sql
SELECT asset_id, display_name, album_path, media_type
FROM media_items
WHERE hidden = 1
ORDER BY display_name COLLATE NOCASE;
```

## State Transitions

### Indexing and availability

```
new asset        -> available = 1, broken = 0, first_seen_at = now
seen again       -> available = 1, last_seen_at = now,
                    broken reset to 0 if modified_at changed
missing (full)   -> available = 0 (row retained)
reappears        -> available = 1, last_seen_at = now
```

### Playback failure

```
load/decode error -> broken = 1, last_error = short message
modified on disk  -> broken = 0 on the next full scan, retried once
```

A broken item is excluded from rounds but remains visible in settings if it was
favorited or hidden; the UI does not offer a "fix" action in the MVP.

### Favorite and hide

```
favorite toggle -> favorite = 1 - favorite
hide active     -> hidden = 1; item leaves the current round immediately
restore         -> hidden = 0; item becomes eligible for the next round
```

Hiding never clears `favorite`. Closing the app or switching sources never clears either
flag.

### Source change

```
select new source -> persist source.*, clear the in-memory round,
                     rescan without deleting old media_items,
                     build a round from rows whose source_id = new source
```

Flags and watch history stay attached to `asset_id`; items from the previous source are
excluded by the source filter, not deleted.

## Validation and Invariants

1. `asset_id` is unique and never reused for a different asset within an install.
2. Every watch event has `0 <= watched_ms <= 3,600,000` and `started_at <= ended_at`.
3. `duration_ms >= 0`; images store 0.
4. `hidden = 1` implies the item is never returned by eligible queries.
5. `broken = 1` implies the item is excluded until its modification time changes.
6. A full scan is required before `available` is set to 0 for missing items; partial
   scans must not hide the library.
7. Raw watch events are never updated in place; corrections are appended.
8. The app never deletes a `media_items` row or its watch events automatically.

## Migrations and Durability

- **v1** is the initial schema. Future versions MUST be additive or use a table rebuild
  that copies all history.
- A migration MUST run in one transaction and MUST NOT drop `watch_events`,
  `media_items`, or `settings` before the new schema is committed.
- If the database cannot be opened or migrated, the app shows an error and leaves the
  file untouched. It MUST NOT delete the database as a recovery strategy.
- WAL mode is enabled for crash resilience; the database is checkpointed on normal
  shutdown.
- OS backups may include the database. There is no export or sync in the MVP.

## Scale Estimates

- Media: up to 10,000 rows, roughly 2 KB each including indexes.
- Watch events: a 5-second flush while playing produces up to 720 events per hour. Two
  heavy hours per day for a year is about 525,000 events; SQLite handles this comfortably
  with the two indexes above.
- Feed rounds: one ordered list of asset IDs (about 8 bytes each plus list overhead), so
  a 10,000-item round is well under 1 MB.

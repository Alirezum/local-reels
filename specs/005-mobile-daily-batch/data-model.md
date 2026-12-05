# Data Model: Mobile Daily Batch

**Feature**: `005-mobile-daily-batch` | **Date**: 2026-12-05

## SQLite

### Table `daily_batches`

| Column | Type | Constraints | Notes |
| --- | --- | --- | --- |
| `date` | TEXT | PRIMARY KEY | Local `YYYY-MM-DD` |
| `size` | INTEGER | NOT NULL | Requested size, 1-500 |
| `folder` | TEXT | NULL | Top-level folder key, `(root)`, or NULL for all |
| `asset_ids` | TEXT | NOT NULL DEFAULT `'[]'` | JSON array of ordered media IDs |
| `created_at` | INTEGER | NOT NULL | Epoch milliseconds of the first save |

No foreign key to `media_items`: batch records deliberately survive rescans and
permanently missing media. A batch render filters against eligible rows.

### Migration

- Version 1 → 2: `CREATE TABLE IF NOT EXISTS daily_batches (...)`.
- No table rebuild, no row rewrite, no destructive action.
- `schemaVersion` becomes 2.

### Operations (`BatchRepository`)

| Operation | Behavior |
| --- | --- |
| `forDate(date)` | Returns one batch or null, preserving JSON order. |
| `previousBefore(date)` | Newest batch with `date < date` or null. |
| `save(...)` | Insert-or-ignore then update size/folder/asset_ids; preserves `created_at`. |
| `delete(date)` | Not exposed; batches are retained for history. |

## Settings keys

| Key | Values | Default |
| --- | --- | --- |
| `batch.size` | Integer string 1-500 | `10` |
| `batch.folder` | Empty string (all) or folder key | empty |

These are last-used setup defaults, separate from the stored daily batch.

## Domain model

### `DailyBatch`

- `date: String`
- `size: int`
- `folder: String?`
- `assetIds: List<String>` (ordered, unique)
- `createdAt: int`

Invariants: `size` is 1-500; `assetIds` contains no blanks and no duplicates;
`folder` is either null, a normalized top-level segment, or `(root)`.

### `BatchController`

| Field | Meaning |
| --- | --- |
| `phase` | `loading`, `setup`, `choice`, `feed`, `empty`, `error` |
| `batch` | Stored record for today, if any |
| `previous` | Most recent earlier record, used by choice |
| `pool` | Hydrated eligible items in stored order |
| `items` | Visible queue; equals `pool` plus optional immediate insert |
| `index` | Active visible item |
| `defaultSize` / `defaultFolder` | Last-used setup values |
| `actionError` / `busy` | Inline operation feedback |

### Phase transitions

```text
loading ──today exists & visible──> feed
   │            └──no visible items──> empty
   ├──previous exists───────────────> choice
   └──none──────────────────────────> setup

choice ──continue──> feed | empty
choice ──new set───> setup
setup  ──start─────> feed | empty
setup  ──cancel────> feed (if pool) | choice (if previous) | setup
feed   ──new set───> setup
feed   ──remove/hide last──> empty
feed   ──load error──> error
error  ──retry─────> loading
```

### Action effects

| Action | Stored `asset_ids` | Visible queue |
| --- | --- | --- |
| Create / continue | Replaced | Rebuilt from stored order |
| Add random | Append unused ID | Insert after active in feed, else rebuild |
| Remove active | Remove ID | Remove item |
| Favorite | Unchanged | Update flag |
| Hide | Unchanged | Remove item from pool/queue |
| Playback failure | Unchanged | Remove item from pool/queue |
| New set | Replaced by new selection | Rebuilt |

## Hydration algorithm

1. Load all eligible media for the active source.
2. Build an ID map.
3. Map stored IDs in order, skipping missing IDs and IDs outside the stored folder.
4. Deduplicate while preserving first occurrence.
5. Set the visible queue to that list.
6. `feed` if non-empty, otherwise `empty`.

## Validation

- Size: clamp numeric input to 1-500; non-numeric falls back to 10 in the form.
- No media in scope: do not save; show a clear action error.
- Add with no unused media: do not save; show a clear action error.
- Empty JSON or malformed rows: treat as an empty batch, never crash.
- Date input: generated internally from `Clock`; no user-supplied dates.

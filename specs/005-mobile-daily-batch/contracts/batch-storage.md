# Contract: Batch Storage

**Feature**: `005-mobile-daily-batch`

**Implementation**: `mobile/lib/data/batch/batch_repository.dart`,
`mobile/lib/data/db/app_database.dart`

## Schema version

- Previous: 1
- Current: 2
- Upgrade path: 1 → 2 creates `daily_batches` only.

```sql
CREATE TABLE IF NOT EXISTS daily_batches (
  date       TEXT PRIMARY KEY,
  size       INTEGER NOT NULL,
  folder     TEXT,
  asset_ids  TEXT NOT NULL DEFAULT '[]',
  created_at INTEGER NOT NULL
);
```

## Repository API

```dart
Future<DailyBatch?> forDate(String date);
Future<DailyBatch?> previousBefore(String date);
Future<DailyBatch> save({
  required String date,
  required int size,
  String? folder,
  required List<String> assetIds,
  required int createdAt,
});
```

### `forDate`

- Exact key match.
- Returns null when absent.
- Parses `asset_ids`; malformed JSON or non-list becomes an empty list.
- Drops non-string and empty IDs.
- Preserves order and collapses duplicates using first occurrence.

### `previousBefore`

- Returns the newest row where `date < ?` ordered by date descending.
- Returns null when there is no earlier row.
- Uses the same parsing rules as `forDate`.

### `save`

- Validates `size` 1-500 and unique non-empty IDs (caller guarantees selection).
- First save inserts `created_at`.
- Later saves update `size`, `folder`, and `asset_ids` but keep the original
  `created_at`.
- One transaction per save; throws on failure.
- Supports Android 10's pre-UPSERT SQLite (insert-or-ignore + update, never
  `ON CONFLICT DO UPDATE`).

## Settings contract

| Key | Read | Write | Missing default |
| --- | --- | --- | --- |
| `batch.size` | `loadBatchSize` | `saveBatchSize` | 10 |
| `batch.folder` | `loadBatchFolder` | `saveBatchFolder` | null |

Values outside 1-500 are clamped on read.

## Non-goals

- No foreign keys to `media_items`.
- No deletion of historical batches.
- No media filesystem writes.
- No web/backend schema or API changes.

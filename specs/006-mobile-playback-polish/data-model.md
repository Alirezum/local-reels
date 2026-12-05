# Data Model: Mobile Playback Polish and Redesign

**Feature**: `006-mobile-playback-polish` | **Date**: 2026-12-05

## Persistent state

No database schema change. Existing entities are reused:

### `daily_batches`

| Field | Type | Notes |
|---|---|---|
| `date` | `TEXT` (YYYY-MM-DD) | Primary key |
| `size` | `INTEGER` | Requested size, 1–500 |
| `folder` | `TEXT NULL` | Top-level folder scope |
| `asset_ids` | `TEXT` (JSON array) | Authoritative stored set and order; not rewritten by paging |
| `created_at` | `INTEGER` | Epoch milliseconds |

**New invariant**: UI passes are permutations of the hydrated visible set. Paging never
calls `save`, so stored `asset_ids` order is stable.

## In-memory models

### `PlaybackProgress`

| Field | Type | Constraint |
|---|---|---|
| `position` | `Duration` | `>= Duration.zero` |
| `duration` | `Duration` | `> Duration.zero` |
| `playing` | `bool` | Current player state |

Derived:

- `fraction = (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)`
- `currentLabel = formatPlaybackTime(position)`
- `totalLabel = formatPlaybackTime(duration)`

Invalid/unknown data is represented by `null`, not by a zero-duration object.

### Feed round

| Field | Type | Notes |
|---|---|---|
| `items` | `List<MediaItem>` | Complete eligible round, one item each |
| `index` | `int` | Active slide, `0..length-1` |
| `roundId` | `int` | Increments when a round is replaced |
| `lastShownId` | `String?` | Used to avoid an immediate repeat first |

The sentinel page index equals `items.length` and is not part of the round.

### Batch pass

| Field | Type | Notes |
|---|---|---|
| `pool` | `List<MediaItem>` | Visible stored set, membership authoritative |
| `items` | `List<MediaItem>` | Current shuffled pass; permutation of `pool` |
| `index` | `int` | Active item in the pass |

Derived: `positionLabel = items.isEmpty ? '0/0' : '${index + 1}/${items.length}'`.

## State transitions

### Feed

```text
active slide i < length-1 --swipe--> index i+1
active slide i == length-1 --swipe--> sentinel (loading)
sentinel + success --> new round, index 0, roundId+1
sentinel + failure --> sentinel (error + retry), old round intact
```

### Batch

```text
active item i < length-1 --swipe--> index i+1
active item i == length-1 --swipe--> new shuffled pass, index 0
addRandom --> insert after active in current pass; append to pool
remove/hide/broken --> remove from items and pool; phase empty when none remain
```

## Validation rules

- A progress object must have `duration > Duration.zero`; otherwise use `null`.
- A batch pass is valid only when its IDs are a permutation of the pool IDs.
- A feed round must contain each eligible ID at most once (existing `buildRound`
  contract).
- No transition may write media files or schema rows.

# Contract: Watch Dashboard Aggregation

**Feature**: `004-mobile-filters-dashboard` | **Version**: 1.0.0

This contract is normative. All dashboard values are derived from append-only
`watch_events` rows joined to `media_items`; no aggregate is persisted.

## 1. Inputs

- Every watch event: `asset_id`, `watched_ms`, `recorded_at`, `id`.
- Every media row, including unavailable rows: `asset_id`, `display_name`, `album_path`.
- `now`: the device's local clock.
- `rangeDays`: one of 7, 30, 90.

Events with `watched_ms <= 0` are ignored for every calculation.

## 2. Sessions and views

For each asset:

1. Sort events by `recorded_at` ascending, then `id` ascending.
2. The first usable event is a view start.
3. Each later event is a view start when
   `recorded_at - previous_recorded_at >= 30_000`.
4. A view start at exactly 30,000 ms is a new view; 29,999 ms is not.

`views` is the number of view starts. `watchedMs` is the sum of `watched_ms` for the
events being aggregated. Session flags are computed over the asset's full history, even
when only a range is displayed.

## 3. Day and week boundaries

- Convert `recorded_at` to the device's local timezone.
- A day key is the local calendar date (`year-month-day`).
- `startDay = localDate(now) - (rangeDays - 1)` days.
- An event is in range when its local day is `>= startDay` and `<= localDate(now)`.
- Daily rows are emitted for every day from `startDay` to `localDate(now)`, oldest
  first, including zero rows.
- Weeks start on Monday. A week key is the local date of the Monday on or before the
  day. Partial first and last weeks are kept.
- Weekly rows are the sum of the daily rows in each week, oldest first.

## 4. Summary (all-time)

- `totalWatchedMs` = sum of every usable event's `watched_ms`.
- `totalViews` = sum of every asset's view starts.
- `distinctItems` = number of assets with at least one usable event.
- `averageMsPerView` = `totalWatchedMs / totalViews`, or 0 when there are no views.

The summary is independent of `rangeDays`.

## 5. Activity (range)

For each in-range event, add `watched_ms` to its local day. Add 1 to the day's views when
the event is a view start. Zero-fill the remaining days. Weekly rows aggregate the daily
rows by Monday key.

## 6. Top items (all-time)

Group by asset over all usable events. For each asset:

- `watchedMs` = sum of `watched_ms`;
- `views` = view starts;
- `displayName` = the media row's `display_name`, or the asset ID when no row exists.

Sort by `watchedMs` descending, then `displayName` case-insensitive ascending, then
`assetId` ascending. Return at most 10.

## 7. Folder breakdown (range)

For each in-range event, map its asset to `folderOf(media.album_path)` using the
feed-filters contract. Missing media rows map to `(root)`. Sum `watched_ms` and view
starts per folder. Sort by `watchedMs` descending, then folder name ascending. Only
folders with at least one in-range event appear.

## 8. Reference vectors

`now = 2026-12-03 12:00:00` local; `rangeDays = 7`; start day `2026-11-27`.

Media:

| Asset | Display name | Album path |
|-------|--------------|------------|
| `a` | A | `DCIM/Camera` |
| `b` | B | `Pictures/Screenshots` |
| `c` | C | `DCIM/Screenshots` |
| `d` | (missing row) | (missing row) |

Events (all local):

| Asset | Local time | Watched ms | Gap from previous | View start |
|-------|------------|------------|-------------------|------------|
| `a` | 2026-11-28 10:00:00.000 | 5000 | — | yes |
| `a` | 2026-11-28 10:00:05.000 | 5000 | 5000 | no |
| `a` | 2026-11-30 09:00:00.000 | 10000 | 1 day+ | yes |
| `b` | 2026-12-03 11:00:00.000 | 15000 | — | yes |
| `b` | 2026-12-03 11:00:29.999 | 1000 | 29999 | no |
| `b` | 2026-12-03 11:01:00.000 | 2000 | 30001 | yes |
| `c` | 2026-11-20 10:00:00.000 | 7000 | — | yes |
| `d` | 2026-12-01 08:00:00.000 | 3000 | — | yes |

Expected summary:

- totalWatchedMs = 48000
- totalViews = 6
- distinctItems = 4
- averageMsPerView = 8000

Expected daily rows (7):

| Day | Watched ms | Views |
|-----|------------|-------|
| 2026-11-27 | 0 | 0 |
| 2026-11-28 | 10000 | 1 |
| 2026-11-29 | 0 | 0 |
| 2026-11-30 | 10000 | 1 |
| 2026-12-01 | 3000 | 1 |
| 2026-12-02 | 0 | 0 |
| 2026-12-03 | 18000 | 2 |

Expected weekly rows:

| Week starting | Watched ms | Views |
|---------------|------------|-------|
| 2026-11-23 | 10000 | 1 |
| 2026-11-30 | 31000 | 4 |

Expected top list:

| Rank | Asset | Watched ms | Views |
|------|-------|------------|-------|
| 1 | a | 20000 | 2 |
| 2 | b | 18000 | 2 |
| 3 | c | 7000 | 1 |
| 4 | d | 3000 | 1 |

Expected folder rows (range):

| Folder | Watched ms | Views |
|--------|------------|-------|
| DCIM | 20000 | 2 |
| Pictures | 18000 | 2 |
| (root) | 3000 | 1 |

## 9. Display rules

- Watch time is formatted as `0s`, `59s`, `1m 0s`, `59m 59s`, or `1h 0m 0s`; seconds
  are rounded to the nearest whole second only at display time.
- Activity charts show minutes, rounded to one decimal for tooltips; the data table
  shows the exact formatted duration.
- Empty sections show a short explanatory message, never an empty frame.
- Every chart has a semantic label and an expandable data table with the same values.

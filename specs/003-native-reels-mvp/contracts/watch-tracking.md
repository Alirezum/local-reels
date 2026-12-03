# Contract: Watch Tracking

**Feature**: `003-native-reels-mvp` | **Status**: Normative

This contract defines when the mobile app accrues watch time, how it flushes events,
and how a view is derived. It mirrors the web tracker and the backend session rule in
`backend/app/services/stats_service.py` and `backend/app/services/watch_service.py`.

## Playback states

The active slide has one of:

- `idle`: no media loaded.
- `paused`: media loaded but not advancing.
- `playing`: a video is advancing.

A photo is always `idle` for tracking purposes and never produces watch events.

## Accrual rule

Watch time accrues only when **all** of the following hold:

1. The item is the active slide.
2. The media is a video.
3. Playback state is `playing`.
4. The app is in the foreground.
5. Audio focus has not been lost.

The tracker MUST stop accrual on pause, slide change, backgrounding, screen lock, audio
focus loss, and app termination. Backgrounded or paused wall-clock time MUST NOT be
included in `watched_ms`.

## Events

A flushed event has:

| Field | Rule |
|-------|------|
| `asset_id` | The active media identity |
| `started_at` | Wall-clock start of the accrued interval (epoch ms) |
| `ended_at` | Wall-clock end of the accrued interval; `>= started_at` |
| `watched_ms` | Actual playing time in the interval, `0 < watched_ms <= 3_600_000` |
| `recorded_at` | Flush time (epoch ms) |

Rules:

- Do not flush an event with `watched_ms == 0`.
- Clamp `watched_ms` to 3,600,000 ms (one hour) per event. A longer continuous watch is
  split across flushes.
- Events are append-only. Corrections are new events; existing rows are never updated
  in place.
- The event stores the asset identity only; there is no foreign key, so history
  survives media removal.

## Flush cadence

- While playing, flush at least every **5,000 ms**.
- Also flush on pause, slide change, app background, screen lock, and termination.
- The flush timer is driven by an injectable clock so tests do not sleep.
- At most the current unflushed interval is lost on a force-quit. The maximum expected
  loss is the 5-second cadence plus scheduling delay.

## View sessions

A view is derived, never stored:

1. Order an item's events by `recorded_at`, then `id`.
2. The first event starts a view.
3. A new view starts when `recorded_at - previous_recorded_at >= 30,000 ms`.
4. Continuous watching, including consecutive 5-second flushes, is one view.
5. A gap of 29,999 ms does not start a new view; 30,000 ms does.

Totals are computed from the events:

```text
views       = number of session starts
watched_ms  = sum of watched_ms for the item
```

These totals feed the discovery weight in `contracts/discovery-selection.md`.

## Numeric vectors

| Events (`recorded_at` gaps) | Views |
|-----------------------------|-------|
| one event | 1 |
| 0 ms, 5000 ms, 10000 ms | 1 |
| 0 ms, 29999 ms | 1 |
| 0 ms, 30000 ms | 2 |
| 0 ms, 30000 ms, 60000 ms | 3 |
| events for different items interleaved | grouped per item |

## Lifecycle requirements

- Backgrounding pauses playback and flushes immediately.
- Returning to the foreground resumes only if the user had not paused manually.
- A slide change flushes the outgoing item before the new item starts.
- A playback failure flushes what was accrued, marks the item broken, and skips it.
- Watch events are retained when the source changes, the media is deleted, or the app
  is upgraded.

## Tests

Unit tests MUST cover accrual gating, the 5-second cadence, pause/background flushes,
the 30-second boundary, clamping, zero-duration suppression, and interleaved items.
Repository tests MUST confirm append-only inserts and that totals survive a rescan.

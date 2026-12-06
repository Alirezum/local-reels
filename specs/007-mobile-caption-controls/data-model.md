# Data Model: Mobile Caption and Playback Controls

**Feature**: `007-mobile-caption-controls` | **Date**: 2026-12-06

## Persistent state

No database schema change. Existing entities are reused:

- `media_items` supplies filename, album, type, duration, and availability.
- `watch_events` continue to be written by `WatchTracker` while a video plays.
- Hidden state remains a flag on `media_items`.

No new table, column, migration, or media write is introduced.

## In-memory models

### `PlaybackProgress` (existing)

| Field | Type | Constraint |
|---|---|---|
| `position` | `Duration` | `>= Duration.zero` |
| `duration` | `Duration` | `> Duration.zero` |
| `playing` | `bool` | Current player state |

Derived:

- `fraction = (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)`
- `currentLabel = formatPlaybackTime(position)`
- `totalLabel = formatPlaybackTime(duration)`

Caption visibility uses `playing`:

```text
progress == null          -> show compact filename (photo/initializing/failed)
progress.playing == true  -> hide filename and album
progress.playing == false -> show compact filename and album
```

### Seek request (new, ephemeral)

| Field | Type | Constraint |
|---|---|---|
| `value` | `Duration?` | `null` means no pending request |
| target | `Duration` | clamped to `0..duration` by the player/controller |

Lifecycle:

1. Scrubber computes `duration * fraction` and writes it to the screen's notifier.
2. The active `ReelPage` listener consumes the value by resetting the notifier to
   `null`.
3. The page calls `seekTo(target)` and republishes `PlaybackProgress`.
4. The request is never persisted and is cleared when the page is disposed or the active
   item changes.

### Hidden preview (new route state)

| Field | Type | Notes |
|---|---|---|
| `item` | `MediaItem` | The hidden item passed from the list |
| `muted` | `bool` | Copied from the app setting |
| `progress` | `ValueNotifier<PlaybackProgress?>` | Owned by the preview screen |
| `seekRequests` | `ValueNotifier<Duration?>` | Owned by the preview screen |
| `appActive` | `bool` | Pauses playback when the app backgrounds |

The route does not change hidden state. Restore remains an explicit action on the list
or can be added to the preview without changing storage.

## Feed and batch captions

Both use the shared `MediaTitle` widget:

| Field | Type | Notes |
|---|---|---|
| `item` | `MediaItem` | Filename and album source |
| `progress` | `ValueListenable<PlaybackProgress?>` | Drives visibility |
| `titleSize` | `double` | Defaults to 20sp |
| `showAlbum` | `bool` | Defaults to true |

The metadata line (`VIDEO · 0:15 · TAKE 2/10`) remains visible while playing; only the
filename and album are conditional.

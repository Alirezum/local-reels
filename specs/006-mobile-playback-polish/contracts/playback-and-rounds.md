# Contract: Playback Progress and Round Transitions

**Feature**: `006-mobile-playback-polish`

## 1. `PlaybackProgress` value

```dart
class PlaybackProgress {
  const PlaybackProgress({
    required this.position,
    required this.duration,
    required this.playing,
  });
}
```

Rules:

1. `duration` MUST be greater than zero.
2. `position` MUST be clamped to `0..duration` before display.
3. A screen MUST expose `ValueNotifier<PlaybackProgress?>`; `null` means “no bar/time.”
4. The notifier MUST be updated only by the active media page.
5. The notifier MUST be cleared when the active page changes, the item is disposed, or
   the item is a photo/failed/unknown-duration video.

## 2. Formatting

```text
invalid or negative  -> "--:--"
< 1 hour             -> "m:ss"
>= 1 hour            -> "h:mm:ss"
```

Seconds are floor-truncated. Minutes under an hour are not zero-padded; seconds always
are. Example: 65.9 s -> `1:05`; 3661 s -> `1:01:01`.

## 3. Feed end-of-round

- PageView item count MUST be `feed.items.length + 1`.
- Builder index `== feed.items.length` MUST render the next-round page, never media.
- `onPageChanged(index == items.length)` MUST call the controller's round advance at
  most once per transition.
- Success: `roundId` increases, `index` becomes 0, page jumps to 0.
- Failure: the current round remains, the page shows an error and a Retry action.
- The next round MUST use `buildRound` and `lastShownId` so the previous last item is
  not first when more than one item exists.

## 4. Batch end-of-pass

- PageView item count MUST be `batch.items.length + 1`.
- Builder index `== batch.items.length` MUST render the next-pass page, never media.
- `onPageChanged(index == items.length)` MUST call `batch.advance()`.
- `advance()`:
  - if `index < items.length - 1`, increments index;
  - otherwise shuffles `pool` into a new pass, avoids repeating the last item first when
    `pool.length > 1`, resets index to 0.
- Every pass MUST be a permutation of `pool`.
- `pool` and the persisted `asset_ids` MUST NOT change when paging.

## 5. Progress bar widget

- Filled fraction: `position / duration`, clamped to `0..1`.
- Track height: 2–3 logical pixels; rounded ends.
- Time label: `current / total`, tabular figures.
- Hidden when progress is `null` or the item is a photo.
- Semantics label: `"Playback progress, {current} of {total}"`.
- The bar is informational; it does not introduce seeking in this feature.

## 6. Offline and storage

- No network calls or `INTERNET` permission.
- No schema change or media writes.
- Batch shuffle state is ephemeral.

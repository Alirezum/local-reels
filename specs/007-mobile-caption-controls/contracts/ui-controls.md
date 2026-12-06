# Contract: Mobile Caption and Playback Controls

**Feature**: `007-mobile-caption-controls`

## 1. `PlaybackScrubber`

```dart
class PlaybackScrubber extends StatelessWidget {
  const PlaybackScrubber({
    super.key,
    required this.progress,
    this.onSeek,
  });

  final ValueListenable<PlaybackProgress?> progress;
  final ValueChanged<Duration>? onSeek;
}
```

Rules:

1. Renders nothing when `progress.value == null`.
2. The visible rail is 2–3 logical pixels high, rounded, amber fill on a hairline track.
3. The seek surface is at least 44 logical pixels high and spans the full widget width.
4. A tap or horizontal drag computes `fraction = localX / width`, clamps it to `0..1`,
   and calls `onSeek(duration * fraction)` when `onSeek != null`.
5. The time label remains `current / total` with tabular figures.
6. Semantics announces `Playback progress, {current} of {total}` and exposes a seek
   action when `onSeek != null`.
7. Photos, failed videos, and unknown durations show no rail.

## 2. `ReelPage` seek channel

```dart
final ValueListenable<Duration?>? seekRequests;
```

Rules:

1. The page listens to the notifier in `initState` and removes the listener in
   `dispose`.
2. A non-null request is consumed by resetting the notifier to `null`.
3. Only the active page (`active == true`) performs the seek.
4. A request before the player is initialized is ignored.
5. After seeking, the page publishes a fresh `PlaybackProgress`.
6. Seeking while paused MUST NOT start playback.

## 3. Caption visibility

```dart
class MediaTitle extends StatelessWidget {
  const MediaTitle({
    super.key,
    required this.item,
    required this.progress,
    this.titleSize = 20,
    this.showAlbum = true,
  });
}
```

Rules:

1. `progress.value?.playing == true` renders no filename or album.
2. Otherwise renders the filename with `maxLines: 2` and the album when non-empty.
3. The filename uses a smaller scale than the previous 30sp title and never covers the
   rail or action rail.
4. Photos show the filename because their progress is `null`.

## 4. Feed chrome

- Top bar: wordmark, order control, Settings. No Feed filters shortcut.
- Action rail: sound, favorite, hide. No Daily batch or Watch dashboard shortcut.
- Settings still exposes Feed filters, Daily batch, and Watch dashboard.
- The filtered-empty state still offers a way to clear filters.

## 5. Hidden preview

- Tapping a `_HiddenTile` pushes a full-screen route with key `hidden-preview`.
- The route shows the item with `ReelPage`, a back control, the playback rail when
  applicable, and the app mute setting.
- Back returns to the hidden list; the Restore action is unchanged.
- A broken item shows the existing `ReelPage` failure message.

## 6. Offline and storage

- No network calls or `INTERNET` permission.
- No schema change, media writes, or new persisted state.
- Seek requests are in memory only.

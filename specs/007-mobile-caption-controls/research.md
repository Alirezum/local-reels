# Research: Mobile Caption and Playback Controls

**Feature**: `007-mobile-caption-controls` | **Date**: 2026-12-06

## 1. How to deliver a seek request to the active player

**Decision**: Add a per-screen `ValueNotifier<Duration?>` (`seekRequests`) passed to every
`ReelPage` and to the scrubber. The active page listens, consumes the request by setting
the notifier back to `null`, calls `VideoPlayerController.seekTo`, and republishes
progress.

**Rationale**: The screen already owns one shared `ValueNotifier<PlaybackProgress?>`
and only the active `ReelPage` publishes to it. Mirroring that pattern keeps the player
controller private to `ReelPage`, avoids global state, and makes the seek testable
without a platform video channel.

**Alternatives considered**:

- Expose the `VideoPlayerController` to the screen: leaks player lifecycle and makes
  page disposal harder.
- Use a `GlobalKey<ReelPageState>`: brittle with `PageView` recycling and private state.
- Add seek to `PlaybackProgress`: mixes a command with a state value and would require
  a second channel anyway.

## 2. How to decide when the filename is visible

**Decision**: Derive visibility from the existing `PlaybackProgress.playing` flag. When
the active item has progress and `playing == true`, hide the filename and album. When
progress is `null` (photo, initializing, failed) or `playing == false`, show a compact
title block.

**Rationale**: No new state is needed, the player already publishes pause/resume, and
photos naturally show their name because they have no transport. The same widget can be
used by the feed, batch, and hidden preview.

## 3. Compact caption sizing

**Decision**: Use a 20sp title with `maxLines: 2`, a 12sp album line, and 6–8dp gaps.
Keep the metadata line at 11sp and the rail below the title. Hide title and album
entirely while playing.

**Rationale**: The previous 30sp title consumed two to three lines on a 360dp-wide
screen. 20sp still identifies the file when paused, while the playing state leaves the
media unobstructed.

## 4. Seek gesture surface

**Decision**: Wrap the 2px rail in a `GestureDetector` inside a 44dp-high
`SizedBox`. Use `LayoutBuilder` for width, `TapDownDetails.localPosition` and
`DragUpdateDetails.localPosition` for the fraction, and call
`onSeek(duration * fraction)`.

**Rationale**: A 2px rail is not a usable touch target. A transparent 44dp surface meets
the accessibility requirement without visually thickening the rail. The fraction is
clamped so taps outside the rail still produce a valid seek.

## 5. Hidden-item preview

**Decision**: Add `HiddenPreviewScreen`, a full-screen route that reuses `ReelPage`,
`PlaybackScrubber`, and the same seek notifier pattern. Pass the existing mute setting
from `SettingsScreen`. Keep the hidden list's Restore button unchanged.

**Rationale**: `ReelPage` already handles photo display, video initialization, looping,
tap-to-pause, reduced motion, and error states. Reusing it avoids a second media
pipeline. A single-item viewer is sufficient; swiping between hidden items is out of
scope.

## 6. Removing feed shortcuts

**Decision**: Delete the `_FilterButton` widget and the Batch/Watch `CircleAction`
entries from `FeedOverlay`, and remove their callbacks from `FeedScreen`. Keep the
Settings entry points and the feed's filtered-empty action.

**Rationale**: Settings already owns all three destinations. Removing the callbacks
instead of hiding the widgets prevents dead code and accidental duplicate navigation.

## 7. Test strategy

**Decision**:

- Scrubber tests use a plain `ValueNotifier` and assert the `onSeek` duration; no video
  platform channel is needed.
- Caption tests pump the shared `MediaTitle` with playing/paused progress and a photo.
- Feed tests assert the removed shortcuts are absent and Settings remains.
- Hidden preview tests use a hidden photo so the route can be exercised without a
  platform video player.

**Rationale**: Keeps the suite fast and deterministic while covering the behavior that
can regress.

# Feature Specification: Mobile Caption and Playback Controls

**Feature Branch**: `007-mobile-caption-controls`

**Created**: 2026-12-06

**Status**: Draft

**Input**: User description: "the name of the file is too big and take the to much space i want name only show when i pause video; batch icon and dashboard both available in settings so the icon on the screen remove that aslo for feed filter do the same; i want be able to click on hidden item in setting and watch them there; and bar in the bottom i want be able to click on them and change the play of it move forward or backward; do this with spec kit"

This feature refines the playback chrome introduced in `006-mobile-playback-polish`.
It supersedes the clause in that feature's contract that the progress bar is
informational only: the rail becomes a seek control.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Seek from the playback rail (Priority: P1)

A viewer watching a video wants to jump forward or backward without leaving the reel.
They tap or drag the thin progress rail at the bottom of the feed, daily batch, or
hidden-item viewer. The video seeks to the touched fraction, the time label updates,
and playback continues from the new position (or stays paused if it was paused).

**Why this priority**: The rail already shows position, so making it interactive is the
most direct playback improvement and applies to every video surface.

**Independent Test**: Pump a scrubber with a 60-second duration, tap its midpoint, and
verify a 30-second seek request. Drag to 75% and verify 45 seconds. Confirm the request
is clamped at both ends and that photos or unknown-duration videos show no rail.

**Acceptance Scenarios**:

1. **Given** an active video with a known duration, **When** the viewer taps the rail,
   **Then** the video seeks to the tapped fraction of the duration.
2. **Given** the viewer drags horizontally on the rail, **Then** the video follows the
   drag and settles at the released fraction.
3. **Given** a paused video, **When** the viewer seeks, **Then** the video remains
   paused at the new position and the time label updates.
4. **Given** a seek near either end, **Then** the target is clamped to `0..duration`.
5. **Given** a photo, a failed video, or an unknown duration, **Then** no rail or time
   label is rendered.
6. **Given** a screen reader, **Then** the rail exposes a seek action and announces the
   current and total time.

---

### User Story 2 - Compact captions that appear when paused (Priority: P1)

A viewer watching a video sees only the small metadata line and the playback rail while
the video plays. The filename and album are hidden so the media stays unobstructed.
Pausing reveals a compact filename (and album) above the rail; resuming hides it again.
Photos show the compact filename because they are static.

**Why this priority**: The large always-on filename is the reported visual problem and
the change affects both the feed and the daily batch.

**Independent Test**: Pump the feed caption with a playing video and verify the filename
is absent; set the progress to paused and verify it appears in a compact style. Pump a
photo and verify the filename appears. Repeat for the batch caption.

**Acceptance Scenarios**:

1. **Given a playing video in the feed or batch, Then the filename and album are hidden.
2. **Given the same video paused, Then a compact filename and album appear above the
   rail without covering the rail or action buttons.
3. **Given a photo or a video that has no transport yet, Then the compact filename is
   shown.
4. **Given large text, Then the filename wraps to at most two lines and the rail and
   actions remain reachable.
5. **Given the user swipes to another item, Then the new item starts in its own
   playing or static state without inheriting the previous caption visibility.

---

### User Story 3 - Watch a hidden item (Priority: P2)

A viewer opens Settings → Hidden items, taps a hidden row, and watches that photo or
video in a full-screen preview. They can pause/resume a video, seek, mute according to
the app setting, and go back to the list to restore the item.

**Why this priority**: Hidden items are currently inspectable only as a thumbnail and
name; the viewer needs to confirm what they are before restoring.

**Independent Test**: Seed one hidden photo, open Hidden items, tap the row, verify the
full-screen preview opens, then press Back and verify the list is still shown. Repeat
with a hidden video and verify playback controls are present.

**Acceptance Scenarios**:

1. **Given a hidden item row, When the viewer taps the row, Then a full-screen preview
   opens for that item.
2. **Given a hidden video, Then the preview plays with the app mute setting and tapping
   the video toggles pause.
3. **Given a hidden photo, Then the preview shows the photo without a transport rail.
4. **Given the preview, When the viewer presses Back, Then the hidden list returns and
   the restore action still works.
5. **Given a broken hidden item, Then the preview shows the existing failure message and
   the viewer can go back.

---

### User Story 4 - Remove duplicate feed shortcuts (Priority: P3)

A viewer uses the feed without duplicate entry points. The Batch, Watch dashboard, and
Feed filters shortcuts are removed from the feed chrome because Settings already owns
those destinations. The feed keeps order, settings, sound, favorite, and hide controls.

**Why this priority**: This is a navigation cleanup that reduces visual clutter; every
destination remains reachable from Settings.

**Independent Test**: Open the feed and verify the filter button, Batch action, and Watch
action are absent while Settings still exposes Feed filters, Daily batch, and Watch
dashboard.

**Acceptance Scenarios**:

1. **Given the feed top bar, Then it shows the wordmark, order control, and Settings;
   no filter button.
2. **Given the feed action rail, Then it shows sound, favorite, and hide; no Batch or
   Watch action.
3. **Given Settings, Then Feed filters, Daily batch, and Watch dashboard still open
   their existing screens.
4. **Given an active filter, Then the feed still applies it even though the shortcut is
   gone; the no-matches state still offers a way to clear filters.

---

### Edge Cases

- A video is still initializing: no rail; the compact filename is shown.
- A seek is requested before the player is initialized: the request is ignored; the
  rail is not visible yet.
- Multiple drag updates arrive quickly: the latest target wins and the player does not
  queue stale seeks.
- Seeking to the exact end keeps the video at its last frame and lets looping proceed
  normally.
- A hidden item has no readable file: the existing failure message appears; the viewer
  can go back and restore or ignore it.
- Large text or a narrow 360×640 screen: the caption wraps, the rail keeps a 44dp hit
  area, and feed/batch actions remain reachable.
- Reduced motion: no new animation is required; seeking is immediate.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: While a video is playing, the feed and batch captions MUST hide the
  filename and album.
- **FR-002**: When the active video is paused, the feed and batch captions MUST show a
  compact filename (maximum two lines) and album above the playback rail.
- **FR-003**: Photos, failed videos, and videos without meaningful progress MUST show
  the compact filename.
- **FR-004**: The compact filename MUST use a smaller type scale than the previous
  30sp display title and MUST NOT overlap the rail or action rail.
- **FR-005**: The feed top bar MUST NOT expose a Feed filters shortcut.
- **FR-006**: The feed action rail MUST NOT expose Daily batch or Watch dashboard
  shortcuts.
- **FR-007**: Settings MUST continue to expose Feed filters, Daily batch, and Watch
  dashboard with their existing behavior.
- **FR-008**: Tapping a hidden-item row MUST open a full-screen preview of that item.
- **FR-009**: The hidden preview MUST support photo display, video playback, tap to
  pause/resume, the app mute setting, and Back navigation.
- **FR-010**: The playback rail MUST accept a tap and horizontal drag and MUST seek the
  active video to `fraction × duration`, clamped to the valid range.
- **FR-011**: Seeking MUST work while playing and while paused; a paused video MUST
  remain paused after a seek.
- **FR-012**: The playback rail hit area MUST be at least 44 logical pixels high while
  the visible rail stays thin.
- **FR-013**: The playback rail MUST expose a screen-reader seek action and the existing
  current/total time announcement.
- **FR-014**: The feature MUST remain offline and read-only: no new package, no network
  permission, no media writes, and no schema change.
- **FR-015**: Existing test keys, copy, actions, and data MUST remain intact except for
  the three intentionally removed feed shortcuts.

### Key Entities

- **PlaybackProgress** (existing): position, duration, and playing flag published by the
  active video page.
- **Seek request** (new, ephemeral): a `Duration?` value sent from a rail to the active
  player; consumed once and never persisted.
- **MediaItem** (existing): source of the filename, album, type, and duration shown in
  captions and the hidden preview.
- **Hidden list** (existing): read-only query of hidden media; no storage change.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A playing video shows no filename in the feed or batch; pausing reveals it
  within one frame in a widget test.
- **SC-002**: Tapping the midpoint of a 60-second rail requests 30 seconds (±1 second);
  dragging to 75% requests 45 seconds (±1 second).
- **SC-003**: A paused video remains paused after a seek in a widget test.
- **SC-004**: The feed contains no Feed filters, Daily batch, or Watch dashboard
  shortcuts, and Settings still opens all three destinations.
- **SC-005**: Tapping a hidden row opens a preview and Back returns to the list in a
  widget test.
- **SC-006**: `dart format`, `flutter analyze`, and the full `flutter test` suite pass;
  the release APK still has no `INTERNET` permission.

## Assumptions

- The existing mute setting applies to the hidden preview; no new setting is added.
- The hidden preview is a single-item viewer, not a feed; swiping to other hidden items
  is out of scope.
- The removed feed shortcuts are not replaced by another feed control; Settings is the
  single navigation surface.
- The compact caption remains part of the bottom chrome; it is not a modal overlay.

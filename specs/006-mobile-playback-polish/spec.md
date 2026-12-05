# Feature Specification: Mobile Playback Polish and Redesign

**Feature Branch**: `006-mobile-playback-polish`

**Created**: 2026-12-05

**Status**: Draft

**Input**: User description: "At the last batch item, the phone stops. It does not wrap to the first item or start another pass. The web reshuffles the batch when it opens and for each new round. The phone keeps the stored order every time. Endless feed / next round: after the last item in the round, the phone stops. The web starts a fresh round. Current/total playback time — web shows it, phone does not. Progress bar — web shows it, phone does not. Add this to phone app. Also install this skill and redesign with this skill … do all of this with spec kit method."

This feature supersedes the stable-rendered-order clause of `005-mobile-daily-batch`: the
stored batch set remains fixed for the day, but its presentation order is shuffled per
round like the web app.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Keep the full feed going (Priority: P1)

A viewer reaches the last slide of a feed round and swipes up once more. Instead of
stopping on the last slide, the app builds the next complete round and starts at its
first item. The item just watched is not shown first again when the library has more
than one eligible item.

**Why this priority**: The feed is the core surface. A round that dead-ends breaks the
reels interaction and contradicts the existing specification (`003` FR-014).

**Independent Test**: With three eligible items, swipe through the round, swipe once
more, and verify a new round starts, the round counter advances, every eligible item is
still included exactly once, and the previous last item is not first.

**Acceptance Scenarios**:

1. **Given** the last slide of a feed round, **When** the viewer swipes up, **Then** a
   new round is built and its first item becomes active.
2. **Given** a new round with more than one eligible item, **Then** the item shown last
   in the previous round is not the first item of the new round.
3. **Given** a library with one eligible item, **When** the viewer swipes past it,
   **Then** the item remains available and a new round starts with that same item.
4. **Given** building the next round takes a moment, **Then** a clear loading state
   appears instead of a frozen last slide.
5. **Given** building the next round fails, **Then** a retry action appears and the
   existing round is not destroyed.
6. **Given** filters, order changes, hidden items, or refreshing the feed, **Then**
   round building keeps using the existing discovery rules.

### User Story 2 - Keep the daily batch going (Priority: P1)

A viewer reaches the last item of today's batch and swipes up. The app starts another
pass through the same stored set in a fresh shuffled order. The batch set and its size
do not change, the position label resets to `1/N`, and a single-item batch loops.

**Why this priority**: The daily batch dead-ending at the final item is the originally
reported bug. The batch is only complete when the viewer can keep watching without
leaving the screen.

**Independent Test**: With a stored batch of four, advance past the last item and verify
a new pass begins, the stored IDs are unchanged, the new pass is a permutation of the
same set, the last item is not first, and `positionLabel` reads `1/4`.

**Acceptance Scenarios**:

1. **Given** the last item of a batch, **When** the viewer swipes up, **Then** a new
   pass starts at the first item of a freshly shuffled order.
2. **Given** a batch of more than one item, **Then** a new pass does not begin with the
   item that ended the previous pass.
3. **Given** a batch of one item, **Then** swiping up loops back to that item.
4. **Given** the viewer opens today's batch, **Then** its items are presented in a
   shuffled order even though the stored order is unchanged.
5. **Given** the viewer leaves and reopens the batch, **Then** the stored set is the
   same and a new shuffled presentation is acceptable.
6. **Given** add, remove, hide, or broken-item actions, **Then** the visible pass stays
   consistent with the stored batch and no duplicate or missing item appears.
7. **Given** the batch progress label, **Then** it reflects position within the current
   pass and every pass starts at `1/N`.

### User Story 3 - See playback position (Priority: P2)

A viewer watching a video sees a thin progress bar and the current/total playback time.
The values update while the video plays, stop changing while paused, reset when the
viewer leaves the item, and stay hidden for photos or when the duration is unknown.

**Why this priority**: The web app shows this information and it makes long videos
navigable. It is a visible parity gap, but the feed and batch must keep working first.

**Independent Test**: Start a video with a known duration, confirm the bar advances and
the clock reads `current / total`, pause and confirm both freeze, swipe away and back and
confirm the bar resets, and open a photo and confirm neither is shown.

**Acceptance Scenarios**:

1. **Given** an active video, **Then** the bar width is `position / duration` and the
   label reads `m:ss / m:ss` (or `h:mm:ss` for hour-long media).
2. **Given** the video is playing, **Then** position updates at least once per second.
3. **Given** the video is paused, **Then** the bar and clock keep the paused position.
4. **Given** the video loops, **Then** the bar returns to the start of the loop.
5. **Given** a photo, a failed video, or an unknown duration, **Then** the progress bar
   and clock are not rendered.
6. **Given** the viewer swipes to another item, **Then** the previous item's progress is
   cleared before the next item reports its own.
7. **Given** a screen reader, **Then** the progress bar has a semantic label with the
   current and total time.

### User Story 4 - A cohesive, intentional redesign (Priority: P3)

The viewer sees a refreshed mobile visual system across the feed, batch, settings, and
dashboard surfaces. The design keeps the dark, media-first character, improves visual
hierarchy, spacing, typography, controls, and playback chrome, and never hides or
weakens existing actions.

**Why this priority**: The user asked for a redesign using the installed
`design-mobile-apps` skill. It is a presentation change over functioning features and
must not regress behavior or accessibility.

**Independent Test**: Walk the feed, batch setup/choice/feed/empty states, settings,
hidden items, and dashboard at phone widths; confirm every action and state remains
reachable, touch targets are at least 44 logical pixels, contrast is readable, and the
new visual language is consistent.

**Acceptance Scenarios**:

1. **Given** any redesigned screen, **Then** all existing actions remain reachable and
   labeled for assistive technology.
2. **Given** the feed or batch, **Then** playback chrome and media actions never overlap
   the caption, safe areas, or progress controls at common phone sizes.
3. **Given** reduced motion or large text settings, **Then** the layout remains usable
   and the design does not rely on motion alone.
4. **Given** the redesign, **Then** no network permission, account, upload, or telemetry
   is introduced.

### Edge Cases

- A feed round has one item: the next round contains that item and loops.
- A batch has one item: every pass contains that item and loops.
- The viewer swipes quickly past the last item: only one round transition may run at a
  time; extra gestures during loading are ignored.
- A next-round load fails: the error is visible and retryable without losing the current
  round.
- A round is rebuilt while items are hidden or broken: the new round includes only the
  currently eligible items.
- A batch item is removed during a pass: the current pass shrinks, the label denominator
  updates, and subsequent passes use the remaining stored set.
- All batch items are removed or hidden: the existing empty state appears.
- A video starts or pauses during a round transition: the previous item stops reporting
  progress.
- Long video durations cross one hour: the label uses `h:mm:ss`.
- The device reports a zero or non-finite duration: the progress UI is suppressed.
- A Sleek design cannot be produced because the API is unavailable: the feature keeps
  the current design and records the dependency instead of inventing a half-applied
  redesign.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The feed MUST build and show a new complete round when the viewer swipes
  past the last slide of the current round.
- **FR-002**: A new feed round MUST use the existing discovery order, filters, hidden
  and broken exclusions, and round-building contract.
- **FR-003**: When more than one item is eligible, the first item of a new round MUST
  NOT be the item that was last shown in the previous round.
- **FR-004**: The feed MUST show a loading state while the next round is built and a
  retryable error if it cannot be built.
- **FR-005**: The daily batch MUST start a new pass when the viewer swipes past the last
  item of the current pass.
- **FR-006**: Each batch pass MUST be a fresh shuffle of the stored batch set, MUST
  contain every currently visible item exactly once, and MUST NOT start with the item
  that ended the previous pass when the set has more than one item.
- **FR-007**: Opening a batch MUST present a shuffled pass while leaving the stored
  `assetIds` order and contents untouched.
- **FR-008**: Batch progress MUST show position within the current pass and reset to
  `1/N` at the start of each pass.
- **FR-009**: A single-item batch MUST loop indefinitely.
- **FR-010**: Batch add, remove, hide, broken-skip, and favorite actions MUST remain
  consistent with the stored set across passes.
- **FR-011**: For the active video, the app MUST show a horizontal progress bar whose
  filled fraction equals current position divided by duration.
- **FR-012**: The app MUST show current and total playback time as `m:ss` or `h:mm:ss`.
- **FR-013**: Playback progress MUST update at least once per second while playing,
  remain stable while paused, and reset when the item is no longer active.
- **FR-014**: Playback progress MUST be hidden for photos and when duration is unknown
  or non-positive.
- **FR-015**: Playback progress MUST expose an accessible semantic label.
- **FR-016**: The redesigned UI MUST preserve every existing action, state, and
  navigation path.
- **FR-017**: The redesign MUST keep interactive targets at least 44 logical pixels,
  respect safe areas, and remain usable with large text and reduced motion.
- **FR-018**: The feature MUST remain fully offline and MUST NOT add `INTERNET` or any
  network call.
- **FR-019**: No web, backend, HTTP API, Docker, or server behavior may change.
- **FR-020**: Automated tests MUST cover round transitions, batch shuffle invariants,
  progress formatting/state, and the redesigned widget states that can run without a
  device.

### Key Entities

- **Feed round**: One complete ordering of every eligible item. A new round replaces the
  current page list and resets the active index to zero.
- **Batch pass**: One shuffled ordering of the currently visible stored batch items. The
  stored set is unchanged across passes.
- **Playback progress**: Current position, duration, and playing state for the active
  video; absent for photos and unavailable durations.
- **Design tokens**: Shared colors, type scale, spacing, radii, and component styles used
  by the redesigned screens.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A viewer can swipe from the last feed slide into a new round in 100% of
  tested rounds, including a one-item library.
- **SC-002**: A viewer can swipe from the last batch item into a new pass in 100% of
  tested batches, including a one-item batch.
- **SC-003**: Across 100 generated batch passes of a fixed set, every pass contains the
  same items exactly once, and no pass starts with the previous pass's final item when
  the set has more than one item.
- **SC-004**: Playback time and bar are visible within one second of a video becoming
  active and are hidden for 100% of photo slides.
- **SC-005**: All existing automated tests continue to pass, and new tests cover the
  three behavioral areas.
- **SC-006**: The redesigned app passes the manual phone checklist at 360×640 and
  420×900 logical sizes without clipped actions or unreachable controls.
- **SC-007**: The release manifest still contains no `android.permission.INTERNET`.

## Assumptions

- The stored daily batch remains the source of truth; shuffling is presentation-only.
- The phone app remains read-only and does not move, rename, or delete user media.
- A dedicated “next round” page at the end of the feed is acceptable; the media itself
  is not duplicated in storage.
- Sleek is the design source requested by the installed skill; if its API is unavailable,
  the visual redesign is the only part that can be deferred.

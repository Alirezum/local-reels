# Feature Specification: Native Offline Reels App

**Feature Branch**: `003-native-reels-mvp`

**Created**: 2026-12-03

**Status**: Draft

**Input**: User description: "Build a native mobile app based on Local Reels that works fully offline on the phone. The first release is a reels MVP: choose a media source, index videos and photos, watch a full-screen feed, favorite and hide media, and track watch time on the device. Batch mode and the dashboard come later."

## Context

Local Reels today is a Vue web app served by a FastAPI process that reads a folder on
a computer. That works at a desk, but it cannot be used as a phone app: there is no
native shell, the phone cannot point the server at its own media library, and a phone
should not need a running computer to watch reels.

This feature adds a **separate native mobile app** for Android and iOS. The app reads
media already on the device, builds the same full-screen reels experience, and keeps
favorites, hidden items, and watch history on the phone. It never contacts a server,
requires no account, and sends nothing off the device. The existing web app and API
remain unchanged and continue to exist for desktop use.

The first release is deliberately narrow: the reels feed only. Daily batch mode, the
analytics dashboard, folder filters, media moves, and server connectivity are out of
scope and will be specified separately. The watch data collected by this release must
be complete enough for a future dashboard.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Choose media and watch the reels feed (Priority: P1)

A person installs the app, grants access to their device photos and videos, chooses
which library or album to use, and immediately starts a full-screen vertical feed of
their own media. Videos autoplay muted when they are on screen, photos sit still, and
swiping moves one item at a time.

**Why this priority**: Without source setup and a working feed, the app has no purpose.
This is the smallest end-to-end release that delivers the product.

**Independent Test**: Install on a clean device, grant access, choose a library, and
confirm that the first item appears full-screen, that swiping advances exactly one
item, and that a video plays muted while it is active and pauses when it leaves.

**Acceptance Scenarios**:

1. **Given** a first launch with no saved source, **When** the user opens the app,
   **Then** it explains why media access is needed, requests permission, and lets the
   user choose the whole library or a single album.
2. **Given** a granted source with at least one supported item, **When** setup
   completes, **Then** the feed opens on the first item without requiring a restart.
3. **Given** an active video slide, **When** it becomes the visible slide, **Then** it
   autoplays muted, loops at the end, and pauses and rewinds when the user swipes away.
4. **Given** an active photo slide, **Then** it is displayed without playback controls
   and does not advance on its own.
5. **Given** a source with no supported media, **When** indexing finishes, **Then** the
   app shows a clear empty state with an action to choose another source.
6. **Given** permission is denied or limited, **Then** the app explains what is
   available, never crashes, and offers a path to change access.
7. **Given** the app is closed and reopened, **Then** the saved source is restored and
   the feed is available without repeating setup.

---

### User Story 2 - Control playback and discovery order (Priority: P2)

A person can tap to pause or resume, mute or unmute, and switch between
less-watched-first discovery and pure random order. The choice survives restarts. When
the feed reaches the end of the library, it starts a fresh round instead of stopping.

**Why this priority**: Playback control and a non-repeating order are what make the
feed usable beyond the first few slides. They are part of the core reels experience.

**Independent Test**: Play a video, pause and resume it by tapping, toggle mute, switch
order, restart the app, and confirm both preferences were kept. Reach the end of a small
library and confirm a new round starts without immediately repeating the last item.

**Acceptance Scenarios**:

1. **Given an active video, When the user taps the screen, Then playback toggles
   between playing and paused without leaving the slide.
2. **Given the feed is muted, When the user unmutes, Then the active video becomes
   audible and the preference applies to subsequent videos and future launches.
3. **Given weighted discovery is active, When a round is built, Then less-watched media
   tends to appear before heavily watched media, and never-watched media is most likely
   to appear first.
4. **Given random order is selected, When a round is built, Then every eligible item is
   equally likely to appear at any position.
5. **Given the last item in a round, When the user swipes forward, Then a new round
   begins and its first item is not the item just shown, unless it is the only eligible
   item.
6. **Given an item that cannot be decoded, When it is encountered, Then it is skipped
   automatically, a brief non-blocking message is shown, and the feed continues.
7. **Given a media library that changes while the app is open, When the app returns to
   the foreground, Then new items can enter the next round and removed items no longer
   appear.

---

### User Story 3 - Favorite and hide media (Priority: P3)

A person can mark the current item as a favorite, hide an item they never want to see
again, and later review and restore hidden items from settings. Both choices persist
across restarts.

**Why this priority**: These are the only personalization controls in the MVP. They are
small, but without them the feed cannot be curated at all.

**Independent Test**: Favorite an item, restart, confirm the heart state; hide a second
item, confirm it leaves the feed immediately and stays gone after restart; restore it
from the hidden list and confirm it becomes eligible again.

**Acceptance Scenarios**:

1. **Given the active item, When the user taps the heart, Then the state changes
   immediately and persists after restart.
2. **Given the active item, When the user hides it, Then it disappears from the feed
   without blocking the next item from loading.
3. **Given hidden items exist, When the user opens the hidden list in settings, Then
   every hidden item is listed with its display name, and each can be restored.
4. **Given an item is both favorited and hidden, Then hiding it removes it from the
   feed while its favorite state is preserved for when it is restored.
5. **Given the user changes the media source, Then favorites and hidden states remain
   attached to the media they were set on.

---

### User Story 4 - Watch history is recorded on the device (Priority: P4)

The app records watch time only while a video is actually playing, stores it locally,
and groups continuous watching into views. No watch data leaves the phone. The data is
kept in a form that a future dashboard can read.

**Why this priority**: The product promise includes trustworthy watch analytics, but
the MVP has no dashboard yet. Recording correctly now avoids losing history that cannot
be reconstructed later.

**Independent Test**: Watch a video for a known duration, pause, background the app,
and force-quit. Confirm the stored duration matches the playing time (within the flush
tolerance), that paused and backgrounded time are excluded, and that a new view is
counted only after a 30-second gap.

**Acceptance Scenarios**:

1. **Given a playing video, When the user pauses, Then no further watch time accrues
   until playback resumes.
2. **Given the user leaves the app or the screen locks, Then playback pauses and watch
   time stops accruing.
3. **Given a continuous watch session, When the user keeps watching the same item,
   Then the time is recorded as one view.
4. **Given a gap of 30 seconds or more between watch events for the same item, Then the
   next event starts a new view.
5. **Given a video is deleted from the device after being watched, Then its historical
   watch data and favorite state remain available for a future dashboard.
6. **Given the app is force-quit, Then at most the last few seconds of watch time are
   lost.

---

### Edge Cases

- Permission denied, permanently denied, or revoked while the app is in use.
- Limited photo-library access on iOS: only the approved subset is visible, and the user
  can manage access without reinstalling.
- A very large library (10,000+ items): the app remains responsive and shows progress
  while indexing.
- Media is in an iCloud-optimized state and is not downloaded on the device: it cannot
  be played offline and is skipped with a message rather than stalling the feed.
- A file is deleted, moved, or renamed outside the app after indexing: the feed skips
  it and history is retained under the old identity.
- Duplicate filenames in different albums: each item remains distinct.
- A broken or unsupported video: the feed skips it and continues.
- The library contains only photos, only videos, one item, or zero items.
- The user hides every item: the feed shows the empty state and points to the hidden
  list.
- The user rotates the device: the current item and playback state are preserved.
- Audio focus is lost to a call or another app: playback pauses instead of continuing
  in the background.
- The app is killed while a watch event is buffered: at most the flush interval is lost.
- Storage is full or the local database cannot be opened: the app reports the problem
  and does not delete existing history.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The app MUST operate fully offline after installation. It MUST NOT
  require an account, server, cloud service, or network connection, and it MUST NOT
  send media, watch data, or diagnostics off the device.
- **FR-002**: On first launch, the app MUST explain why media access is required and
  request it through the platform's standard permission flow.
- **FR-003**: The user MUST be able to choose the whole device media library or a single
  album as the active source, and the choice MUST persist across launches.
- **FR-004**: The app MUST handle granted, limited, denied, and revoked permission
  states without crashing, and MUST provide a way to retry or open system settings.
- **FR-005**: The app MUST index supported videos and photos from the selected source,
  including nested albums, and MUST show progress while doing so.
- **FR-006**: The feed MUST become usable after the first batch of items is indexed,
  without waiting for the entire library.
- **FR-007**: Each item MUST have a stable identity for the life of the install so that
  favorites, hidden state, and watch history survive rescans and source changes.
- **FR-008**: The feed MUST present one full-screen item per page with vertical
  scroll-snap behavior and MUST NOT show two active items at once.
- **FR-009**: A video on the active page MUST autoplay muted, loop, and pause and rewind
  when it leaves the active page. A photo MUST be displayed statically.
- **FR-010**: Tapping the active video MUST toggle play and pause.
- **FR-011**: A mute control MUST be available, its state MUST persist, and it MUST
  apply to every video.
- **FR-012**: The default discovery order MUST favor less-watched media. Never-watched
  media MUST receive the highest weight; heavily watched media MUST remain eligible but
  appear later on average.
- **FR-013**: The user MUST be able to switch to pure random order, and that preference
  MUST persist.
- **FR-014**: When a round is exhausted, the app MUST build a new round and MUST avoid
  making the last-shown item the first item of the new round unless it is the only
  eligible item.
- **FR-015**: Media that fails to load or decode MUST be skipped automatically and
  recorded as broken so it is not retried every round. The feed MUST keep working.
- **FR-016**: The user MUST be able to favorite the active item, and the state MUST
  persist and be visible on the feed.
- **FR-017**: The user MUST be able to hide the active item, and it MUST leave the feed
  immediately and remain excluded across launches.
- **FR-018**: Settings MUST include a hidden-items list where each item can be restored.
- **FR-019**: Watch time MUST accrue only while a video is actively playing, the app is
  in the foreground, and the item is the active slide.
- **FR-020**: Playback MUST pause when the app is backgrounded, the screen locks, audio
  focus is lost, or the item leaves the active page.
- **FR-021**: Watch events MUST be flushed to local storage at least every 5 seconds
  while playing, and on pause, slide change, backgrounding, and app termination.
- **FR-022**: A view MUST be defined by a 30-second inactivity gap for the same item;
  continuous watching MUST count as one view, and a gap of 30 seconds or more MUST
  start a new view.
- **FR-023**: Watch history MUST be derived from stored events rather than from a
  mutable counter, and it MUST be retained when the underlying media disappears.
- **FR-024**: The app MUST rescan the selected source on launch and when it returns to
  the foreground, adding new items and excluding removed ones without losing history.
- **FR-025**: All persistent state MUST remain in the app's private storage, MUST
  survive upgrades, and MUST NOT require a network migration.
- **FR-026**: The app MUST provide accessible controls: screen-reader labels, a minimum
  44×44 point touch target, visible focus/pressed states, and respect for the system
  reduced-motion setting.
- **FR-027**: The app MUST support portrait orientation for the feed; rotating the
  device MUST preserve the active item and playback position.
- **FR-028**: The app MUST show a clear, actionable message for empty libraries, empty
  results after hiding, missing permissions, and unavailable media.
- **FR-029**: The app MUST NOT modify, move, or delete user media. All media access is
  read-only.
- **FR-030**: The app MUST expose the active source, mute, order, hidden items, and
  app/build version in a settings screen.

### Key Entities *(include if feature involves data)*

- **Media source**: The user-selected library or album. Holds a display name, a source
  identifier, the permission scope, and the last index time.
- **Media item**: One video or photo. Holds a stable identity, display name, album
  path, media type, duration for videos, dimensions, availability state, broken flag,
  favorite flag, hidden flag, and last-seen time.
- **Watch event**: One flushed interval of actual playback. Holds the media identity,
  start and end timestamps, watched duration, and when it was recorded.
- **View session**: A derived grouping of watch events for the same item, separated by
  at least 30 seconds of inactivity. Not stored separately; computed from events.
- **Feed queue / round**: The ordered set of eligible items for the current pass. It is
  rebuilt at round end and when the order or source changes.
- **Preference**: A small persisted setting such as source, mute, order, or last active
  item. Stored separately from media and watch data.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A new user can go from first launch to a playing first slide in under 60
  seconds for a 1,000-item library, including permission and source selection.
- **SC-002**: A 1,000-item library finishes indexing in under 30 seconds on a mid-range
  device, and the feed is usable before indexing completes.
- **SC-003**: The feed maintains 60 frames per second on a mid-range device, with fewer
  than 1% janky frames during a 60-second swipe session.
- **SC-004**: With airplane mode enabled, 100% of MVP flows (setup, feed, playback,
  favorite, hide, restore, watch history) complete without an error.
- **SC-005**: Recorded watch time is within ±1 second of actual playing time over a
  60-second test, and paused, backgrounded, and non-active time contribute zero.
- **SC-006**: A 30-second inactivity gap produces exactly one additional view; a 29-
  second gap does not.
- **SC-007**: After 100 favorite/hide toggles and 10 restarts, persisted state matches
  the last action for every tested item.
- **SC-008**: A library containing 5% broken or unsupported files reaches the end of a
  round without stalling for more than 2 seconds on any single item.
- **SC-009**: Reopening the app restores the source, mute, order, favorite, hidden, and
  watch-history state in 100% of restart tests.
- **SC-010**: Zero network requests occur during a full app session, verified by the
  platform's network inspector and by the absence of an internet permission on Android.

## Assumptions

- The app is a new, separate mobile client; the existing web app, API, database schema,
  and Docker deployment remain unchanged.
- One person uses one device and one active media source at a time. Multi-user profiles
  and multi-device sync are not part of the MVP.
- All selected media is stored locally on the device. iCloud-optimized assets that are
  not downloaded, and cloud-only providers, are outside the offline guarantee and are
  skipped rather than fetched.
- The app reads the system media library; it does not manage arbitrary filesystem
  folders on platforms that do not expose them.
- The device OS provides the codecs. The app supports the video and photo types the
  platform can decode; unsupported types are treated as broken and skipped.
- Watch history is recorded from the first version even though the dashboard ships
  later, so the data is available when that feature arrives.
- The MVP is English-only and portrait-first; tablet-specific layouts and landscape
  layouts are deferred.
- The app targets Android 10 (API 29) and iOS 15 or newer; older versions are not
  supported.
- The design follows the existing Local Reels visual language: near-black canvas,
  content-first full-screen media, restrained translucent chrome, and the existing
  purple-pink-gold accent used sparingly.
- Platform app-store packaging, signing, and release distribution are handled outside
  this feature; the deliverable is a buildable debug app and documented release steps.

## Out of Scope

- Daily batch mode and batch continuation.
- The analytics dashboard, charts, and historical reports.
- Folder filters, favorites-only filtering, and hidden-item statistics.
- Moving, renaming, deleting, or uploading media.
- Server mode, LAN streaming, account sync, or any network feature.
- Sharing, captions, comments, playback speed, picture-in-picture, and casting.
- Multiple simultaneous media sources.
- iOS/Android release-store submission assets and signing automation.

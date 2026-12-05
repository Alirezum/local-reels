# Feature Specification: Mobile Daily Batch

**Feature Branch**: `005-mobile-daily-batch`

**Created**: 2026-12-05

**Status**: Draft

**Input**: User description: "add batch like the function in the web ... do with the spec kit. The other web features are already in the app; only the batch is missing."

> **Superseded in part by `006-mobile-playback-polish`**: the stored batch set and its
> `asset_ids` order remain authoritative on disk, but the mobile UI now presents a fresh
> shuffled pass when the batch opens and whenever the viewer passes the last item. The
> stable-rendered-order requirement below is historical; see `006` for current behavior.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Create and reopen today's batch (Priority: P1)

A viewer wants a small, fixed set of media for the day instead of the endless full
library. They open Daily batch, choose how many random items to include and optionally
a top-level folder, and start watching. Reopening the app later that day returns the
same items in the same order, even after a restart.

If today's batch already exists it opens directly. If it does not and a previous batch
exists, the viewer can either continue with the previous set or create a fresh one.
With no history, the setup form opens immediately.

**Why this priority**: A daily batch is only useful if it is stable. Creation,
persistence, and resume are the core value and match the web app's batch contract.

**Independent Test**: Seed media in nested folders, create a batch of three from a
parent folder, close and reopen the feature, and verify the same three items appear in
the same order. Repeat with a previous-day batch to exercise continue.

**Acceptance Scenarios**:

1. **Given** no batch history, **When** Daily batch opens, **Then** the setup form
   offers a size from 1 to 500 (default 10) and a whole-library or folder scope.
2. **Given** a seeded library, **When** the viewer starts a batch of three from
   `DCIM`, **Then** exactly three eligible items from `DCIM` and its subfolders are
   stored for today.
3. **Given** today's batch was already stored, **When** Daily batch reopens, **Then**
   the stored items appear in their stored order with no re-selection.
4. **Given** yesterday's batch exists and today has none, **When** the feature opens,
   **Then** the viewer can continue yesterday's set or start a new one.
5. **Given** the viewer continues a previous batch, **Then** its size, folder, and
   item order are copied into today's batch.

---

### User Story 2 - Work through the batch (Priority: P2)

While watching the daily batch, the viewer sees progress and scope, can favorite or
hide the active item, remove it from today's batch, add one random unused item from
the same scope, or start a new set.

**Why this priority**: These actions are the usable part of the web batch once the
fixed set exists.

**Independent Test**: With a batch of four, verify progress changes while paging,
favoriting persists, hiding removes the item from view, removing shrinks the batch,
adding picks an unused item in scope, and starting a new set replaces today's batch.

**Acceptance Scenarios**:

1. **Given** a batch of four, **When** the viewer advances to the second item, **Then**
   progress reads `2/4` and the scope label is visible.
2. **Given** the active item, **When** the viewer favorites it, **Then** the heart
   state and stored favorite flag change immediately.
3. **Given** the active item, **When** the viewer removes it, **Then** it is deleted
   from today's stored batch and the next item becomes active.
4. **Given** a scope with unused media, **When** the viewer adds a random item, **Then**
   one unused eligible item is appended and appears without leaving the batch.
5. **Given** every item in scope is already in the batch, **When** the viewer adds,
   **Then** an explanatory message appears and the batch is unchanged.
6. **Given** the viewer hides or a file fails to play, **Then** it leaves the current
   queue but remains recoverable through the existing hidden/broken flows.
7. **Given** the last item is removed or hidden, **Then** the empty-batch state offers
   a new set, adding a random item, and returning to the full feed.

---

### User Story 3 - Reach the batch from the app (Priority: P3)

The viewer can open Daily batch from the full-screen feed and from Settings, and
return to the feed without losing the day's stored batch. Dashboard access remains
available in Settings.

**Why this priority**: The feature is invisible if it cannot be found, but it depends
on the first two stories.

**Independent Test**: Open the feature from both entry points, verify the setup or
stored batch loads, leave, and reopen to the same state.

**Acceptance Scenarios**:

1. **Given** the full-screen feed, **When** the viewer taps the batch action, **Then**
   Daily batch opens.
2. **Given** Settings, **When** the viewer taps Daily batch, **Then** Daily batch opens.
3. **Given** the viewer leaves Daily batch, **When** they return later the same day,
   **Then** the same stored batch appears.
4. **Given** the dashboard tile, **Then** it remains present in Settings.

### Edge Cases

- A folder contains fewer items than the requested size: the batch stores every
  available item once.
- A scope has no eligible media: creation fails with a clear message and today's
  previous batch, if any, is untouched.
- Stored items later become hidden, broken, unavailable, or fall outside the stored
  folder: they are not rendered and the progress denominator reflects remaining items.
- Stored IDs are unique; duplicates are collapsed while preserving first-seen order.
- The size field receives zero, a negative number, a decimal, or text: it is clamped
  or rejected into the 1-500 range before storage.
- Date rollover while the screen is open does not rewrite the batch; a new day is
  evaluated the next time the feature loads.
- An upgraded database from schema version 1 keeps all media, flags, and watch
  history and gains the batch table in place.
- A single-item batch loops back to the same item.
- The root folder can be selected and includes only media whose album path is empty.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The native app MUST store one daily batch per local calendar date with
  a requested size, optional top-level folder, ordered media IDs, and creation time.
- **FR-002**: Batch IDs MUST be selected randomly without replacement from eligible,
  available, non-hidden, non-broken media in the requested scope.
- **FR-003**: A folder scope MUST include that folder's nested subfolders using the
  same segment-aware matching as feed filters; an empty folder scope means the whole
  library.
- **FR-004**: The selected ID order MUST be persisted and rendered exactly on reload;
  merely opening a batch MUST NOT reshuffle or re-select it.
- **FR-005**: If today's batch exists it MUST open before any setup or history prompt.
  Otherwise the most recent earlier batch MUST offer continue or new; with no history,
  setup MUST open directly.
- **FR-006**: Continuing a previous batch MUST copy its size, folder, and ID order
  into today's record.
- **FR-007**: The viewer MUST be able to favorite the active item, hide it, remove it
  from today's batch, add one random unused item from the batch scope, and replace the
  batch through setup.
- **FR-008**: Adding an item MUST exclude every ID already stored in the batch, even
  when it is currently hidden or otherwise not rendered.
- **FR-009**: Removing the active item MUST persist the shortened ID list; hiding or a
  playback failure MUST not silently delete it from the stored batch.
- **FR-010**: Size MUST be constrained to 1-500 inclusive and default to 10; the last
  used size and folder MUST be restored for the next setup.
- **FR-011**: The batch MUST be reachable from the full-screen feed and Settings, and
  Dashboard access MUST remain in Settings.
- **FR-012**: The feature MUST remain offline and read-only: no new permission, no
  network access, and no move, rename, or delete of user media.
- **FR-013**: Existing media, favorites, hidden state, and watch history MUST survive
  the schema upgrade, and batch writes MUST be atomic per operation.
- **FR-014**: Batch selection and random addition MUST live in one UI-independent
  implementation with injectable randomness for tests.

### Key Entities

- **Daily batch**: One date-keyed record. Attributes: local date, requested size,
  optional top-level folder, ordered media IDs, created time. Relationship: IDs refer
  to media rows but the record never owns or deletes the files.
- **Batch view state**: Current phase (loading, setup, choice, feed, empty, error),
  hydrated items, active index, busy/action error, and last-used setup defaults.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Reopening today's batch on the same device produces the identical item
  order 100% of the time.
- **SC-002**: A viewer can create and start a batch in two taps after entering a size
  and optional folder, with no network request.
- **SC-003**: Every batch action (favorite, hide, remove, add) updates SQLite and the
  visible queue consistently; automated tests cover each transition.
- **SC-004**: The existing full test suite and analyzer stay green, and the release
  APK still requests no `INTERNET` permission.
- **SC-005**: An upgrade from schema 1 preserves existing rows and adds batch storage
  without user action.

## Assumptions

- The mobile app remains an offline, read-only adapter; web-only server tasks such as
  moving files between folders are intentionally excluded.
- The web app, backend, and HTTP API are unchanged.
- "Liked" is the existing favorite flag; the mobile feed's favorites-only filter is
  already implemented and is not redefined here.
- Batch order stability takes precedence over the web view's per-render shuffle,
  because the project constitution requires stored batches to render deterministically.
- Batch records can accumulate one row per day; pruning old rows is out of scope.

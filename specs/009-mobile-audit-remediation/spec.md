# Feature Specification: Mobile Audit Remediation

**Feature Branch**: `009-mobile-audit-remediation`

**Created**: 2026-12-30

**Status**: Draft

**Input**: User description: "Fix all delivered mobile audit findings with Spec Kit and create atomic local commits."

This feature resolves the verified code-level bugs from the mobile audit and the
selected low-risk recommendations. It changes only the Flutter mobile app in
`mobile/` and its spec/documentation. It does not change the web app, backend, HTTP
API, Docker configuration, schema, or the release permission set.

## Context

The audit of the offline Flutter client found reliability, lifecycle, state, and
accessibility defects that do not show up in the existing happy-path tests. The
existing product contracts remain in force: local-only/read-only media access, dark
theme, 44dp targets, large-text support, reduced motion, stable stored batches, and
no Android `INTERNET` permission in release builds.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Playback failures affect only the failing item (Priority: P1)

A viewer is browsing the feed. A video that cannot be decoded, or an iCloud-only asset
that is not downloaded, is skipped with a short message naming that item. Neighbouring
preloaded pages never cause the current item to be marked broken. Previously broken
items get another chance after a complete rescan, while a rescan that is interrupted
does not clear their status.

**Why this priority**: Attributing a failure to the wrong item removes playable media
and can cascade through the feed. Offline-only behavior is a core product promise.

**Independent Test**: Seed three videos, fail an offscreen item, then fail the active
item; verify only the active item is removed and marked broken, and that the skip
message names it. Mark an item broken, complete a rescan, and verify it is eligible
again; interrupt a rescan and verify the broken flag remains.

**Acceptance Scenarios**:

1. **Given** an offscreen page fails while another item is active, **When** the failure
   occurs, **Then** no message appears and the active item is not marked broken.
2. **Given** the failed page later becomes active, **When** its failure is visible,
   **Then** exactly that item is marked broken, skipped, and named in the message.
3. **Given** an item is marked broken, **When** a full rescan completes, **Then** the
   item is eligible again and can be retried once.
4. **Given** an item is marked broken, **When** a rescan is interrupted before
   completion, **Then** the broken flag is unchanged.
5. **Given** a video initialization finishes after the page changed or was disposed,
   **Then** the stale controller is disposed and never reports or updates the new item.

---

### User Story 2 - Media stays local and bounded (Priority: P1)

On iOS, an asset that is not locally available is treated as unavailable instead of
being handed to a platform call that may wait on iCloud or the network. Thumbnail
requests are time-limited, deduplicated, and stored in a bounded least-recently-used
cache instead of clearing everything or growing without limit.

**Why this priority**: The app promises offline playback. A timeout that assumes local
availability can stall playback or trigger a hidden network fetch, and unbounded
thumbnail work causes memory churn while browsing.

**Independent Test**: Exercise the thumbnail cache beyond both its entry and byte
limits and verify oldest entries are evicted, recent entries remain, and a new request
for an evicted key reloads it. Inspect the media source to confirm availability checks
precede both file and thumbnail reads and that timeouts return unavailable rather than
optimistically available.

**Acceptance Scenarios**:

1. **Given** iOS local-availability lookup times out, **Then** the asset is reported
   unavailable and no file is returned.
2. **Given** an asset is not locally available, **Then** neither file playback nor a
   thumbnail is attempted.
3. **Given** a thumbnail request exceeds its timeout or fails, **Then** it returns null
   instead of hanging or throwing.
4. **Given** the cache exceeds 80 entries or its byte budget, **Then** least-recently-
   used entries are evicted, and cache hits refresh recency.
5. **Given** two concurrent requests for the same thumbnail, **Then** one loader call
   is made and both receive the same result.

---

### User Story 3 - Permissions and rescans are refreshed on return (Priority: P1)

A viewer changes media permission in system settings and returns to the app. Onboarding
and the permission gate immediately show the new permission state. If a saved source's
permission was revoked while the app was open, the feed is replaced by the permission
gate without deleting history or flags. Returning to the app refreshes permission and
requests one rescan; a request made while a scan is already running is queued instead
of dropped.

**Why this priority**: Permission changes are a normal OS lifecycle event; stale
permission UI or a dropped scan leaves the app unusable until restart.

**Independent Test**: Pump onboarding and the permission gate with a fake media source
that changes permission while the app is paused, resume the app, and verify the UI
updates. Trigger a rescan while indexing and verify a second complete scan runs after
the first. Revoke permission on the app root and verify the gate appears.

**Acceptance Scenarios**:

1. **Given** onboarding or the permission gate opened system settings, **When** the app
   resumes, **Then** current permission is queried and the UI reflects the result.
2. **Given** permission becomes granted while the app was in the background, **Then**
   the app leaves the gate and begins indexing without a restart.
3. **Given** permission is revoked while the feed is open, **When** the app resumes,
   **Then** the permission gate is shown and existing database rows are preserved.
4. **Given** a rescan is requested while indexing is active, **Then** it is queued and
   starts once the active scan finishes, without overlapping scans.
5. **Given** the app backgrounds, **Then** playback and watch accrual pause; returning
   resumes playback only when it was not manually paused.

---

### User Story 4 - Feed filters apply in order without stale reloads (Priority: P2)

A viewer taps several folders or the favorites switch in quick succession. Each change
is persisted and applied in order; an older reload never overwrites a newer one or
reorders the round unexpectedly. Folder rows only say they include subfolders when the
folder actually has nested descendants.

**Why this priority**: Rapid taps in a bottom sheet are common and currently create
out-of-order writes and random round changes.

**Independent Test**: Delay filter saves and eligibility reads, tap multiple filters
quickly, and verify final filter state, persisted settings, one consistent round per
change, and no stale response applied. Verify root and flat-folder rows omit the
subfolder phrase while nested folders show it.

**Acceptance Scenarios**:

1. **Given** two filter changes are made quickly, **When** the first save or load is
   slow, **Then** changes apply in tap order and the latest filter and round win.
2. **Given** a slow load is superseded by a newer load, **Then** the older result is
   discarded and `roundId` reflects only the applied rounds.
3. **Given** a folder has nested descendants, **Then** its filter row says it includes
   subfolders; a flat folder or the root folder does not.
4. **Given** the filter sheet is open, **Then** controls remain usable while an update
   is in progress and the final displayed state matches persisted state.

---

### User Story 5 - Dashboard and batch state stay truthful (Priority: P2)

The dashboard shows four distinct summary metrics instead of repeating total views,
and a failed refresh is visible even when older stats are still on screen. Batch
favorite, hide, broken-skip, add, and remove actions are guarded against concurrent
taps and write errors. Batch content rolls over to the new local day when the app is
resumed or the day changes. Batch pages rebuild once per controller notification, and
hidden-item thumbnails are reused across rebuilds; restore failures are shown.

**Why this priority**: These defects hide failures, show contradictory numbers, and
can permit duplicate writes or stale batch content.

**Independent Test**: Load dashboard stats, make the next refresh fail, and verify an
error with retry remains visible while old data stays. Make a batch write fail and
verify the action error is shown and state rolls back or stays consistent. Advance the
clock across midnight and verify the batch reloads for the new day. Count thumbnail
loads across parent rebuilds and verify one call.

**Acceptance Scenarios**:

1. **Given** stats are loaded, **When** refresh fails, **Then** an error message and
   retry action are visible and last good stats remain until retry succeeds.
2. **Given** the dashboard summary, **Then** total views appears once and the four
   cards show watch time, total views, distinct items, and average view time.
3. **Given** a batch favorite or hide write fails, **Then** controls re-enable, the
   visible state stays consistent with the database, and the error is shown.
4. **Given** a batch action is writing, **Then** favorite, hide, add, and remove cannot
   start overlapping writes.
5. **Given** the local date changes while the batch screen remains open, **Then** the
   batch reloads for the new day and offers the previous day's batch.
6. **Given** hidden items rebuild for any reason, **Then** each visible thumbnail is
   requested once unless its item or source changes.
7. **Given** restoring a hidden item fails, **Then** the item remains listed and an
   error message is shown.

---

### User Story 6 - Captions, accessibility, and launch surfaces are coherent (Priority: P3)

Long video durations display with hour rollover everywhere. The feed's media page
exposes its state and tap action to assistive technology, including paused/playing
state. The onboarding privacy sheet scrolls at small heights and large text. Android and
iOS launch surfaces use the app's near-black canvas instead of white.

**Why this priority**: These are accessibility and polish issues that affect trust and
comfort but do not corrupt data.

**Independent Test**: Render durations over an hour in feed and batch captions and
verify `h:mm:ss`. Inspect feed semantics while playing and paused. Open the privacy
sheet at a small viewport with 2x text scale and verify no overflow with a scrollable
action. Parse the launch resources and verify dark backgrounds.

**Acceptance Scenarios**:

1. **Given** a 65-minute video, **Then** both feed and batch meta captions show
   `1:05:00` using the shared clock formatter.
2. **Given** a video page, **Then** its semantic label identifies the media and
   playing/paused state (or failure) and exposes a tap action with a play/pause hint.
3. **Given** a photo page, **Then** it is labelled as a photo and has no playback tap
   action.
4. **Given** a short screen or large text, **When** the privacy sheet opens, **Then**
   all copy and the acknowledge button are reachable by scrolling without overflow.
5. **Given** Android light mode or iOS, **Then** the launch window is near-black before
   Flutter draws its first frame, with no white flash.

---

### Edge Cases

- A video failure can occur before initialization, during `play`, in the player error
  listener, or while the page is offscreen or the app is backgrounded; it must be
  reported at most once and only when the failing item is active.
- Item identity can change while `fileFor` or `initialize` is awaiting; the stale
  result must not mutate or fail the new page.
- Broken items are retried after one complete rescan but not on every round or partial
  scan.
- Thumbnail cache accounting must handle a single image larger than the byte budget
  without retaining it or corrupting totals.
- Permission refresh can race with indexing or an in-flight source change; stale
  results must not overwrite the current source.
- Filter mutations can be tapped rapidly while the sheet is open; all must settle in
  order and no unhandled async error may escape.
- Batch day rollover while a user is in setup/feed/empty must produce the valid state
  for the new day rather than keeping yesterday's date key.
- Restore or write failures must never remove an item from the visible list or leave
  UI controls permanently disabled.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Reel failure handling MUST attribute failures to the item passed to the
  page, defer reporting until that page is active and foregrounded, and report each
  failure at most once.
- **FR-002**: Video initialization MUST ignore/dispose stale async completions after
  item change or disposal; playback toggle and visibility transitions MUST handle
  platform errors without uncaught async exceptions.
- **FR-003**: Feed and batch controllers MUST expose broken-skip operations keyed by
  asset ID, and screens MUST call them with the failed item rather than the current
  item.
- **FR-004**: A complete successful index scan MUST clear broken flags for the scanned
  source; interrupted/failed scans MUST NOT clear them. Existing modification-time
  recovery MUST remain.
- **FR-005**: File and thumbnail access MUST verify local availability with a timeout
  whose timeout result is unavailable, and MUST NOT attempt retrieval for unavailable
  assets. File and thumbnail requests MUST have bounded timeouts and return null on
  error.
- **FR-006**: Thumbnail caching MUST be bounded by both entry count and total bytes,
  must evict least-recently-used entries, must update recency on hits, and MUST
  deduplicate concurrent requests for the same key. Invalidation MUST clear stale
  cached thumbnails.
- **FR-007**: Onboarding and permission-gate screens MUST observe app lifecycle resume
  and refresh current permission without prompting, including after returning from
  system settings.
- **FR-008**: The app root MUST verify current permission on resume, show the
  permission gate when access is denied, preserve stored history/flags, update the
  saved permission scope, and queue rescans rather than dropping requests made while
  indexing.
- **FR-009**: Filter mutations MUST be serialized in user-action order; loads MUST be
  version-guarded so only the newest request can publish items/round state; stale
  results and async errors MUST not overwrite newer state.
- **FR-010**: Folder filter options MUST distinguish folders with nested descendants
  from flat and root folders; the subfolder copy MUST appear only when true.
- **FR-011**: Dashboard summary MUST present each available metric once (watch time,
  total views, distinct items, average view) and refresh failures MUST show a visible
  error with retry while preserving last good data.
- **FR-012**: Batch favorite and hide actions MUST guard against busy overlap, catch
  persistence errors, restore/adjust optimistic state consistently, and surface the
  error. Broken-skip MUST be keyed by item and also handle write errors.
- **FR-013**: Batch screen MUST rebuild from a single listener mechanism and MUST
  reload for a new local day when the app resumes or the date changes while visible.
- **FR-014**: Hidden-screen thumbnails MUST cache their future per item/source and
  restore MUST disable duplicate taps and show an error if persistence fails.
- **FR-015**: Feed and batch duration labels MUST use the shared clock formatter with
  `h:mm:ss` above one hour.
- **FR-016**: The feed media page MUST expose semantic label/state and a button/tap
  action for videos while keeping photos inert.
- **FR-017**: The onboarding privacy sheet MUST be scrollable and overflow-free at
  small heights and large text.
- **FR-018**: Android and iOS native launch surfaces MUST use the dark canvas color
  (`#0C0B0A`) regardless of system light/dark mode.
- **FR-019**: The feature MUST NOT change the database schema, revision, web/backend
  code, HTTP API, Docker files, runtime dependencies, or release permissions. The
  release manifest MUST remain without `INTERNET`.
- **FR-020**: Existing actions, copy, keys, tests, 44dp targets, large-text behavior,
  and reduced-motion behavior MUST be preserved except where this spec explicitly
  changes copy/behavior.

### Key Entities

- **Playback page failure**: Per-page state (`failed`, `reported`) plus item identity;
  reported once when active and foregrounded.
- **Thumbnail cache entry**: Key (`assetId:width:height`), bytes, recency; constrained
  by an entry cap and byte budget; also an in-flight request map for deduplication.
- **Permission/lifecycle state**: Current source, saved permission scope, active
  permission gate flag, and queued rescan flag; no new persisted rows.
- **Filter mutation queue**: Ordered async operations in `FeedController`; no persisted
  shape change beyond existing `FeedFilter` settings.
- **Batch daily key**: Existing local `YYYY-MM-DD` date key checked against the injected
  clock for rollover.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Regression tests demonstrate offscreen failure creates zero skips for the
  active item, activation reports exactly the failing item once, and complete rescan
  restores broken eligibility.
- **SC-002**: Cache tests exceed 80 entries and the byte cap, verifying bounded size,
  LRU order, hit refresh, and single-flight behavior.
- **SC-003**: Lifecycle tests verify onboarding/gate refresh on resume, permission
  revocation routing to the gate, and queued rescan execution without overlap.
- **SC-004**: Rapid filter mutation tests verify final in-order state and discard a
  stale load. Folder UI tests verify subfolder copy is conditional.
- **SC-005**: Dashboard tests show each summary metric once and a visible refresh error
  with retry after failure. Batch tests verify guarded failed writes, daily rollover,
  one rebuild per notification, and rollback.
- **SC-006**: Hidden-screen tests count one thumbnail load across rebuilds and verify
  restore failure keeps the item and shows an error.
- **SC-007**: Accessibility/visual tests cover hour formatting, feed semantic state,
  privacy-sheet overflow, and dark launch resources.
- **SC-008**: `dart format`, `flutter analyze --no-pub`, and the full `flutter test
  --no-pub` suite pass, and no release permission regression is introduced.

## Assumptions

- The existing `photo_manager` plugin is retained; because its iOS retrieval code may
  internally allow network access, Dart-side local-availability gating plus timeouts is
  the enforceable boundary, and residual plugin behavior is documented for device
  verification.
- Device-only checks (real iCloud-only assets, hardware/gesture Back, launcher masks,
  TalkBack, and real seeking) remain manual verification items, not automated gates.
- Existing local database data and settings require no migration because no schema or
  key changes are introduced.

# Feature Specification: Mobile Feed Filters and Watch Dashboard

**Feature Branch**: `004-mobile-filters-dashboard`

**Created**: 2026-12-03

**Status**: Draft

**Input**: User description: "Add the web app's folder filter and favorites-only feed mode to the APK, add the watch-time dashboard (daily/weekly charts, most-watched list, folder breakdown), and make folder selection include media in nested subfolders."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Filter the feed by folder and favorites (Priority: P1)

A viewer wants to narrow the full-screen feed without changing the indexed source. They
open a filter sheet, pick one or more top-level folders, and optionally turn on
favorites-only. The feed rebuilds from matching media, and a folder selection includes
every item in that folder's nested subfolders. Filters survive an app restart and can be
cleared in one action.

**Why this priority**: This is the most requested parity gap. It makes large libraries
usable and directly fixes the reported case where choosing a folder did not show media
from its subfolders.

**Independent Test**: Seed media in `DCIM/Camera`, `DCIM/Screenshots`, and `Pictures`,
select the `DCIM` folder plus favorites-only, and verify the feed contains only favorited
items under both `DCIM` paths. Restart and confirm the filters persist; clear them and
confirm the full feed returns.

**Acceptance Scenarios**:

1. **Given** a library with items in `DCIM/Camera` and `DCIM/Screenshots`, **When** the
   viewer selects the `DCIM` folder, **Then** the feed contains items from both paths.
2. **Given** an unfiltered feed, **When** the viewer enables favorites-only, **Then**
   only favorited items remain and the active item stays put when it still matches.
3. **Given** active folder and favorites filters, **When** no eligible item matches,
   **Then** the feed shows a clear "no matches" state with a one-tap clear action.
4. **Given** active filters, **When** the app restarts, **Then** the same folders and
   favorites-only state are restored and applied to the new round.
5. **Given** a folder filter is active, **When** the viewer changes the discovery order,
   **Then** the order changes within the filtered set without losing the filters.

---

### User Story 2 - Choose a folder source that includes subfolders (Priority: P2)

On Android, a viewer setting up the app wants to choose a top-level media folder rather
than a single flat album. The source picker shows folders with counts that include all
nested subfolders. Choosing one indexes every photo and video beneath it, so media in
`DCIM/Camera` appears when `DCIM` is selected. On iOS, where the photo library has no
filesystem folders, the picker keeps listing albums and does not invent a folder tree.

**Why this priority**: The original source picker only listed flat albums/buckets. Even
with a feed filter, a viewer could not choose a parent folder as the indexed source and
get its subfolders.

**Independent Test**: On Android, create media in a parent folder and a nested folder,
choose the parent in onboarding, and verify the indexed count and feed include both.
Re-select the source and confirm the count is stable.

**Acceptance Scenarios**:

1. **Given** Android media in `DCIM/Camera` and `DCIM/Screenshots`, **When** the source
   picker loads, **Then** it shows one `DCIM` entry whose count is the sum of both.
2. **Given** the `DCIM` source is selected, **When** indexing completes, **Then** the
   feed contains media from both the parent and nested folders.
3. **Given** iOS media, **When** the source picker loads, **Then** it lists albums, not
   filesystem-style folders.
4. **Given** a folder source is active, **When** the viewer rescans, **Then** new media
   in any nested subfolder is indexed and missing media is marked unavailable.

---

### User Story 3 - Review watch history in a dashboard (Priority: P3)

A viewer opens a dashboard from the feed or settings to see how much they watched. It
shows all-time totals, a 7/30/90-day activity chart with daily and weekly grouping, the
ten most-watched items, and a folder breakdown. Everything is derived from the local
watch events already stored on the device.

**Why this priority**: The watch data is already recorded; the dashboard turns it into
the remaining major web-app feature without adding any network or account dependency.

**Independent Test**: Seed watch events across several days and folders, open the
dashboard, switch ranges and daily/weekly modes, and compare every total, view count,
and folder slice with the contract vectors. Disable the network and repeat.

**Acceptance Scenarios**:

1. **Given** recorded watch events, **When** the dashboard opens, **Then** all-time
   watch time, views, distinct items, and average per view are shown.
2. **Given** the 30-day range, **When** the viewer switches to 7 or 90 days, **Then**
   the activity chart and folder breakdown update while all-time cards stay unchanged.
3. **Given** the activity section, **When** the viewer switches between daily and
   weekly, **Then** weeks start on Monday and the totals are unchanged, only grouped.
4. **Given** no watch events, **When** the dashboard opens, **Then** it shows an
   informative empty state instead of blank charts.
5. **Given** an event for media that is no longer available, **When** the dashboard
   loads, **Then** its history still contributes to totals and appears with a fallback
   name.

---

### Edge Cases

- A folder path has a trailing slash, mixed case, or an empty value; grouping still
  produces one stable folder key and never double-counts.
- Selecting every folder is equivalent to no folder filter; clearing filters resets
  both folder and favorites state.
- The active item stops matching after a filter change; the feed rebuilds and does not
  show an item outside the filter.
- Favorites-only is enabled and the viewer unfavorites the active item; it leaves the
  round and the next matching item becomes active.
- The range has no events; daily rows are still zero-filled for the requested days.
- An event sits exactly on a local midnight or exactly 30,000 ms after the previous
  event; day attribution and view boundaries follow the contracts.
- Daylight-saving transitions change a local day's length; grouping uses local calendar
  dates, not fixed 24-hour buckets.
- Media was removed after being watched; dashboard totals and top list keep the stored
  display name or a neutral fallback.
- The dashboard is opened while a video is playing; opening and closing it must not
  corrupt the watch tracker or the feed position.
- Permission is limited; the picker and filters only expose visible media.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The feed MUST support selecting zero or more top-level folder filters,
  and selecting a folder MUST include media in all of its nested subfolders.
- **FR-002**: The feed MUST support a favorites-only filter that combines with folder
  filters and with both discovery orders.
- **FR-003**: Folder and favorites filters MUST persist in the on-device database and be
  restored on launch.
- **FR-004**: The filter UI MUST show each folder's eligible item count, the active
  filter state, and a single action that clears all filters.
- **FR-005**: When filters match nothing, the feed MUST show a dedicated empty state
  with a clear-filters action; it MUST NOT show the generic "no media" state.
- **FR-006**: On Android, the source picker MUST list top-level media folders with
  counts that include nested subfolders, and choosing one MUST index all descendants.
- **FR-007**: On iOS, the source picker MUST keep listing albums and MUST NOT fabricate
  filesystem folders; folder filtering there groups by the indexed album path.
- **FR-008**: The dashboard MUST show all-time total watch time, total views, distinct
  items watched, and average watch time per view.
- **FR-009**: The dashboard MUST offer 7-, 30-, and 90-day ranges for activity and
  folder breakdown; the top-ten list and summary remain all-time.
- **FR-010**: Activity MUST support daily and weekly grouping, with weeks starting on
  Monday in the device's local timezone and zero-filled days inside the range.
- **FR-011**: The dashboard MUST show the ten most-watched items by total watch time,
  with watch time and view count.
- **FR-012**: The dashboard MUST show watch time and views by top-level folder for the
  selected range, using the same folder identity as the feed filter.
- **FR-013**: View counts MUST continue to use the 30-second session gap, and watch
  time MUST continue to come only from recorded playback events.
- **FR-014**: The dashboard MUST be reachable from the feed and from settings, and MUST
  provide refresh, loading, error, and empty states.
- **FR-015**: All new behavior MUST remain offline and read-only; no new permission,
  network call, account, or upload is allowed.

### Key Entities

- **MediaSource**: The indexed scope. Kinds are whole library, album (iOS/fallback), and
  folder (Android). A folder source owns a top-level folder prefix.
- **MediaItem**: An indexed photo or video with `albumPath`, favorites, hidden, and
  availability state. `albumPath` is the source of folder identity.
- **FeedFilter**: The persisted folder set and favorites-only flag applied to the
  eligible media before a round is built.
- **WatchEvent**: An append-only playback record with asset, start/end, watched
  milliseconds, and recorded timestamp.
- **DashboardSummary**: All-time total watch time, views, distinct items, and average.
- **DailyActivity**: One local calendar day (or Monday-start week) with watch time and
  views, zero-filled across the selected range.
- **FolderActivity**: Watch time and views for one top-level folder in the range.
- **TopWatchedItem**: Asset identity, display name, all-time watch time, and views.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A folder selection that has nested subfolders returns 100% of matching
  eligible items and zero items outside the selected folder tree in automated tests.
- **SC-002**: Filters survive a restart in 100% of runs and never produce an item that
  violates the active folder or favorites predicate.
- **SC-003**: On Android, a parent-folder source count equals the sum of its descendant
  album counts in the source picker.
- **SC-004**: Dashboard totals, view counts, top list, and folder slices match the
  contract vectors exactly (watch time to the millisecond, views as integers).
- **SC-005**: The existing 48 tests plus the new filter, folder, and dashboard tests all
  pass, and `flutter analyze` reports no issues.
- **SC-006**: The release APK still requests no `INTERNET` permission and the dashboard
  works with networking disabled.

## Assumptions

- Folder identity is the first non-empty segment of `albumPath`; this mirrors the web
  app's top-level folder rule and includes descendants.
- Android's media store exposes folder paths; iOS has logical albums, so its folder
  grouping falls back to the indexed album path.
- The dashboard uses the device's local timezone for day and week boundaries.
- Watch sessions keep the existing 30-second gap and 5-second flush contracts.
- No database table is added; filter preferences live in the existing settings table.
- Charts are rendered with Flutter's own painting APIs to avoid a new dependency.
- The web app, backend, and HTTP API remain unchanged.

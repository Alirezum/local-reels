# Research: Mobile Feed Filters and Watch Dashboard

**Feature**: `004-mobile-filters-dashboard` | **Date**: 2026-12-03

## Decisions

### 1. Folder identity is the top-level album path segment

**Decision**: Derive a folder key from `MediaItem.albumPath` by normalizing separators
and taking the first non-empty segment. Empty paths map to `(root)`. Matching a folder
includes the exact key and every `folder/…` descendant.

**Rationale**: The web app uses `top_folder(relpath)` and filters with `LIKE 'name/%'`,
so a selected folder already includes nested files. Reusing that rule keeps the mobile
filter and dashboard consistent with the desktop product and avoids a second folder
taxonomy.

**Alternatives considered**:
- Store a separate `folder` column: requires a schema migration for a value that is
  cheap to derive.
- Exact-path filtering: reproduces the reported bug where nested media disappears.
- Full folder tree with arbitrary depth: more UI than the web app and unnecessary for
  the MVP.

### 2. Android folder sources use `relativePathAsync` and virtual paging

**Decision**: Build top-level folder options by grouping non-all `AssetPathEntity`
buckets by the first segment of `relativePathAsync`, summing `assetCountAsync`. When a
folder source is indexed, resolve every bucket under that prefix and page across them
with `getAssetListRange`.

**Rationale**: Android's media store exposes flat buckets, not a navigable tree.
`relativePathAsync` is the only reliable way to recover the parent folder. Virtual
paging keeps `MediaIndexer` unchanged and avoids indexing the whole library for a small
folder.

**Alternatives considered**:
- Index the whole library and filter rows: simpler but wastes time and battery on large
  libraries and complicates progress totals.
- Ask the user for a filesystem path: Android scoped storage does not provide a general
  folder picker for the media library, and it would break iOS parity.

### 3. iOS keeps albums

**Decision**: On iOS, `sources()` returns albums (plus the all-media option) and folder
sources are not offered. Folder filtering groups by the indexed album path.

**Rationale**: `PHAssetCollection` has no filesystem path; `relativePathAsync` is always
null. Inventing folders would mislead users. Albums are the platform-native equivalent,
and a folder filter over an album source still works.

### 4. Filtering happens in Dart on the eligible list

**Decision**: `MediaRepository.eligible()` stays unchanged. `FeedController` loads the
eligible list once per rebuild, applies favorites and folder predicates, then calls the
existing round builder.

**Rationale**: The eligible list is already loaded for weighted selection, so filtering
in memory adds no query cost. It keeps folder semantics in one pure helper, makes tests
fast, and avoids SQL escaping issues with folder names.

**Alternatives considered**:
- Add `WHERE` clauses to `eligible`: duplicates folder semantics in SQL and makes
  favorites-only empty-state handling harder to test.
- Filter after the round is built: could produce a short or empty round and break the
  no-repeat rule.

### 5. Dashboard aggregation is a pure Dart function

**Decision**: `WatchRepository.allEvents()` and `MediaRepository.allItems()` feed a pure
`buildDashboardStats` function. It computes per-asset session starts, summary totals,
daily buckets, Monday weeks, top items, and folder slices in one pass.

**Rationale**: SQLite date functions operate in UTC and vary by platform build. Local
calendar grouping, DST, and the 30-second session rule are easier to specify and test in
Dart. The data volume for a personal library is small enough for an in-memory pass.

**Alternatives considered**:
- SQL `date(recorded_at)` grouping: timezone-dependent and awkward to test on the host.
- Store pre-aggregated counters: violates the append-only/derived-stat principle and
  makes corrections impossible.
- Add a chart package: unnecessary for simple bars and a doughnut; custom painting keeps
  the APK lean and offline.

### 6. Filter preferences live in the settings table

**Decision**: Persist `feed.folders` as a JSON array of folder keys and
`feed.favorites_only` as `0`/`1`. No schema migration.

**Rationale**: The settings table already exists for order, mute, and source. Adding two
keys is backward compatible and survives upgrades.

### 7. Local timezone, Monday weeks

**Decision**: Day keys use `DateTime.fromMillisecondsSinceEpoch(ms)` in local time.
Weeks start on Monday and are built from local date-only values.

**Rationale**: Matches how a viewer reads "today" and "this week". The contract fixes the
behavior so tests can pin dates independent of the host timezone.

### 8. Dashboard entry points

**Decision**: Add a chart button to the feed overlay and a "Watch dashboard" tile in
settings. Both push the same screen with the shared repositories and clock.

**Rationale**: The overlay is the fastest path while watching; settings is discoverable.
The dashboard does not touch playback state, so opening it pauses nothing.

## Open Questions

None. The feature is scoped to the existing offline adapter; batch tools, media moving,
and arbitrary filesystem folders remain out of scope.
